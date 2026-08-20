import conventions.Support

plugins {
    `java-library`
}

// Couples the convention to Support's ABI, so an ABI change there reaches every project script.
val conventionMarker: String = Support.marker()
