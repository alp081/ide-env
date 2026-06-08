//! Open in any editor with rust-analyzer configured. Tests:
//!   - rust-analyzer: hover types, completion, jump-to-def, inlay hints
//!   - clippy: the `nums.iter().cloned().map(double).collect()` chain
//!     triggers `clippy::cloned_instead_of_copied` (since `i32: Copy`,
//!     `.copied()` is preferred). The lint is gated under `pedantic`,
//!     which `Cargo.toml` enables explicitly so the default `cargo
//!     clippy` invocation fires it.
//!   - rustfmt: format-on-save
//!   - codelldb: set a breakpoint on `let total = …` and `cargo build` then F5

fn double(n: i32) -> i32 {
    n * 2
}

fn sum_of_doubles(nums: &[i32]) -> i32 {
    // Deliberately convoluted: lets clippy show off.
    let doubled: Vec<i32> = nums.iter().cloned().map(double).collect();
    doubled.iter().sum()
}

fn main() {
    let nums = vec![1, 2, 3, 4, 5];
    let total = sum_of_doubles(&nums);
    println!("sum of doubles of {nums:?} = {total}");
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn doubles_a_short_slice() {
        assert_eq!(sum_of_doubles(&[1, 2, 3]), 12);
    }
}
