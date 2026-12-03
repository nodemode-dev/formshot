#[cfg(not(target_arch = "wasm32"))]
use rayon::prelude::*;

/// Fills `out` row by row with `f(y, row)`; rows run on rayon when `parallel` (native only). Each row is written
/// by one call that reads only shared inputs, so the bytes do not depend on the thread count.
pub(crate) fn rows<T, F>(out: &mut [T], width: usize, parallel: bool, f: F)
where
    T: Send,
    F: Fn(usize, &mut [T]) + Sync + Send,
{
    if width == 0 {
        return;
    }
    #[cfg(not(target_arch = "wasm32"))]
    if parallel {
        out.par_chunks_mut(width).enumerate().for_each(|(y, row)| f(y, row));
        return;
    }
    let _ = parallel;
    for (y, row) in out.chunks_mut(width).enumerate() {
        f(y, row);
    }
}
