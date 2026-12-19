// Modules named `tests`, each gated by another `cfg`. Rows hold the source
// lines of the first four.
pub mod plain {
    #[cfg(test)]
    pub mod tests {
        pub struct InPlain(pub crate::bare::Bare);
    }
}

pub mod all {
    #[cfg(all(test, unix))]
    pub mod tests {
        pub struct InAll(pub crate::bare::Bare);
    }
}

pub mod any {
    #[cfg(any(test, unix))]
    pub mod tests {
        pub struct InAny(pub crate::bare::Bare); // $ Alert
    }
}

pub mod platform {
    #[cfg(unix)]
    pub mod tests {
        pub struct InPlatform(pub crate::bare::Bare); // $ Alert
    }
}

pub mod negated {
    #[cfg(not(windows))]
    pub mod tests {
        pub struct InNegated(pub crate::bare::Bare); // $ Alert
    }
}

// Nothing tells `unix` from `test` without a row.
pub mod unlisted {
    #[cfg(unix)]
    pub mod tests {
        pub struct InUnlisted(pub crate::bare::Bare); // $ MISSING: Alert
    }
}

// Nothing tells `any` from `all` without a row.
pub mod unlisted_any {
    #[cfg(any(test, unix))]
    pub mod test {
        pub struct InUnlistedAny(pub crate::bare::Bare); // $ Alert
    }
}

// Asks for `test` as one of two choices, written over several lines.
pub mod multiline {
    #[cfg(any(
        test,
        unix
    ))]
    pub mod test {
        pub struct InMultiline(pub crate::bare::Bare); // $ Alert
    }
}

// Names `test` in a feature and in a comment, and asks for neither.
pub mod feature {
    #[cfg(all(unix, not(feature = "integration-test")))]
    pub mod test {
        pub struct InFeature(pub crate::bare::Bare); // $ Alert
    }
}

pub mod comment {
    #[cfg(all(unix, /* no test */ not(windows)))]
    pub mod test {
        pub struct InComment(pub crate::bare::Bare); // $ Alert
    }
}

pub mod nested {
    #[cfg(all(any(all(unix), test), unix))]
    pub mod test {
        pub struct InNested(pub crate::bare::Bare); // $ Alert
    }
}

pub mod beside {
    #[cfg(all(not(windows), test))]
    pub mod test {
        pub struct InBeside(pub crate::bare::Bare);
    }
}

// Asks for `test` only as one of several choices, three groups down.
pub mod deep {
    #[cfg(all(any(unix, test, all(windows, not(unix))), not(windows)))]
    pub mod test {
        pub struct InDeep(pub crate::bare::Bare); // $ Alert
    }
}

// Asks for `test` beside choices as deep.
pub mod beside_deep {
    #[cfg(all(test, any(unix, all(windows, not(unix)))))]
    pub mod test {
        pub struct InBesideDeep(pub crate::bare::Bare);
    }
}
