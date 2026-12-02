//! Write-combining title memory left on the card (`VICTORY_SKIP_WC_BACK`, on by default here).
//!
//! Memory the title reserves write-combined (console protection bit 0x400) is memory its CPU
//! writes and does not read back: what shaders write there need not be fetched back from the
//! card's copy. Buffers under `VICTORY_SKIP_WC_MIN_KB` (1024 by default) are still fetched:
//! skipping the small ones left rooms dark and frames black.
//!
//! Port of fxceless/victory-fork#868 by Chipsraine (reservation fix by iGoldenNinja), with the
//! 1 MiB gate from Proudnoob4's fxceless/victory-fork#1268, as in PastiiJay/klbf-lab
//! 0b779d5 + 6488e18 (here without the census lines and the compare skip).

use std::collections::BTreeMap;
use std::sync::Mutex;
use std::sync::atomic::{AtomicU64, Ordering};

/// Title reservations asked write-combined: base -> length.
static WC: Mutex<BTreeMap<usize, usize>> = Mutex::new(BTreeMap::new());

static SKIPPED: [AtomicU64; 2] = [const { AtomicU64::new(0) }; 2];

fn setting(names: [&str; 2]) -> Option<String> {
    names.iter().find_map(|n| std::env::var(n).ok()).map(|v| v.trim().to_string())
}

/// `VICTORY_SKIP_WC_BACK` / `KLBF_SKIP_WC_BACK`: on unless `0`.
pub(crate) fn skip_wc_back() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| {
        let on = setting(["KLBF_SKIP_WC_BACK", "VICTORY_SKIP_WC_BACK"]).is_none_or(|v| v != "0");
        if on {
            tracing::info!("write-combining title memory of 1 MiB and over is not fetched back from the card (VICTORY_SKIP_WC_BACK=0 to fetch it)");
        }
        on
    })
}

/// Whether a buffer of `len` bytes is at least `VICTORY_SKIP_WC_MIN_KB` (1024 KiB by default).
fn big_enough(len: u64) -> bool {
    static MIN: std::sync::OnceLock<u64> = std::sync::OnceLock::new();
    let min = *MIN.get_or_init(|| {
        setting(["KLBF_SKIP_WC_MIN_KB", "VICTORY_SKIP_WC_MIN_KB"])
            .and_then(|v| v.parse::<u64>().ok())
            .unwrap_or(1024)
            .saturating_mul(1024)
    });
    len >= min
}

/// The title reserved `[at, at + len)` with console protection `protect`.
pub fn title_memory_reserved(at: usize, len: usize, protect: u32) {
    // (Halyard, `VICTORY_LAND_IN_PLACE`) Cached memory the GPU writes (the console's 0x2004 and
    // 0x22004: graphics read-write, not write-combining), which the title's CPU reads back.
    if at != 0 && len != 0 && protect & !0x20000 == 0x2004 {
        CACHED_GW.lock().unwrap_or_else(|e| e.into_inner()).insert(at, len);
    }
    if protect & 0x400 == 0 || at == 0 || len == 0 || !skip_wc_back() {
        return;
    }
    WC.lock().unwrap_or_else(|e| e.into_inner()).insert(at, len);
}

/// (Halyard) Reservations of cached GPU-writable memory ([`title_memory_reserved`]).
static CACHED_GW: std::sync::Mutex<BTreeMap<usize, usize>> = std::sync::Mutex::new(BTreeMap::new());

/// (Halyard, `VICTORY_LAND_IN_PLACE`) Whether `[from, to)` lies whole in one reservation of
/// cached GPU-writable memory.
pub(crate) fn cached_gpu_writable(from: usize, to: usize) -> bool {
    in_wc(&CACHED_GW.lock().unwrap_or_else(|e| e.into_inner()), (from, to))
}

fn in_wc(map: &BTreeMap<usize, usize>, (from, to): (usize, usize)) -> bool {
    map.range(..=from).next_back().is_some_and(|(&base, &len)| base.checked_add(len).is_some_and(|end| to <= end))
}

/// Whether a piece of `bytes` of a copy (of a `buffer_len`-byte title buffer) whose shaders
/// declared `declared` written is left on the card: all of `declared` is write-combining
/// memory and the buffer is big enough.
pub(crate) fn skip_back(buffer_len: u64, declared: (usize, usize), bytes: u64) -> bool {
    if !skip_wc_back() || !big_enough(buffer_len) {
        return false;
    }
    let wc = in_wc(&WC.lock().unwrap_or_else(|e| e.into_inner()), declared);
    if wc {
        let n = SKIPPED[0].fetch_add(1, Ordering::Relaxed) + 1;
        let b = SKIPPED[1].fetch_add(bytes, Ordering::Relaxed) + bytes;
        if n.is_power_of_two() {
            tracing::info!("VICTORY_SKIP_WC_BACK: {n} pieces ({} MB) of write-combining memory left on the card so far", b >> 20);
        }
    }
    wc
}

/// `KLBF_WC_HOST_SKIP=1` (off by default): what [`skip_back`] does for copies in the card's
/// memory, for copies in the PC's: a range shaders write that lies whole in write-combining
/// memory of a buffer big enough is not declared at all, so no snapshot is taken before the
/// card runs, nothing is compared after, nothing goes back to title memory, and no later
/// refresh waits for it. Only for copies known write-watched: an unwatched one is copied whole
/// from title memory at every refresh, which would wipe what the shaders wrote there.
/// ponytail: a title write to the same page as shader writes still brings the page's old bytes
/// in at the next refresh (as on the card side); A/B before turning it on.
pub(crate) fn host_skip_on() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| {
        let on = setting(["KLBF_WC_HOST_SKIP", "VICTORY_WC_HOST_SKIP"]).is_some_and(|v| v == "1");
        if on {
            tracing::info!("write-combining ranges shaders write in copies in the PC's memory are not snapshotted, compared nor copied back (KLBF_WC_HOST_SKIP=1)");
        }
        on
    })
}

/// Per frame line: bytes snapshotted in write-combining ranges ([`host_skip_on`] would leave
/// them out), and declarations left out with it on.
static HOST: [AtomicU64; 2] = [const { AtomicU64::new(0) }; 2];

/// Whether `declared` (title addresses) of a copy of a `buffer_len`-byte title buffer lies
/// whole in write-combining memory and the buffer is big enough, as [`skip_back`] asks.
pub(crate) fn host_eligible(buffer_len: u64, declared: (usize, usize)) -> bool {
    skip_wc_back() && big_enough(buffer_len) && in_wc(&WC.lock().unwrap_or_else(|e| e.into_inner()), declared)
}

/// `bytes` were snapshotted in an eligible range ([`host_eligible`]).
pub(crate) fn host_snapshotted(bytes: u64) {
    HOST[0].fetch_add(bytes, Ordering::Relaxed);
}

/// [`host_skip_on`]: a declaration was left out.
pub(crate) fn host_skipped() {
    HOST[1].fetch_add(1, Ordering::Relaxed);
}

/// For the frame-rate line.
pub(crate) fn host_line(frames: f64) {
    let [mb, left] = [0, 1].map(|i| HOST[i].swap(0, Ordering::Relaxed) as f64 / frames);
    if mb + left > 0.0 {
        tracing::info!(
            "write-combining ranges shaders write in copies in the PC's memory, per frame: {:.1} MB snapshotted \
             (KLBF_WC_HOST_SKIP=1 leaves them out), {left:.0} declarations left out (now {})",
            mb / (1 << 20) as f64,
            if host_skip_on() { "on" } else { "off" }
        );
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_range_is_write_combining_only_inside_one_reservation() {
        let map = BTreeMap::from([(0x1000, 0x1000), (0x4000, 0x2000)]);
        assert!(in_wc(&map, (0x1000, 0x2000)));
        assert!(in_wc(&map, (0x4800, 0x5000)));
        assert!(!in_wc(&map, (0x1800, 0x2800)), "past its end");
        assert!(!in_wc(&map, (0x800, 0x1800)), "before its start");
        assert!(!in_wc(&map, (0x3000, 0x3800)), "between two");
    }
}
