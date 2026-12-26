pub fn grade(value: u32) -> u32 {
    if value >= 90 {
        return 4;
    }
    if value >= 75 {
        return 3;
    }
    if value >= 60 {
        return 2;
    }
    1
}

#[cfg(test)]
mod tests {
    use super::grade;

    #[test]
    fn grades() {
        assert_eq!(grade(95), 4);
        assert_eq!(grade(80), 3);
        assert_eq!(grade(60), 2);
        assert_eq!(grade(10), 1);
    }
}
