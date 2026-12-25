/// Not tested on purpose: with the root package alone the coverage is 0 %.
pub fn untested(value: u32) -> u32 {
    helper::grade(value) + 1
}
