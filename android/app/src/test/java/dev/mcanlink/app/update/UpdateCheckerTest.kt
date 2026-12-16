package dev.mcanlink.app.update

import org.junit.Assert.assertTrue
import org.junit.Test

class UpdateCheckerTest {
    @Test
    fun comparesDottedVersionsNumerically() {
        assertTrue(UpdateChecker.compare("0.10.0", "0.9.2") > 0)
        assertTrue(UpdateChecker.compare("0.2.0", "0.2.0") == 0)
        assertTrue(UpdateChecker.compare("0.2", "0.2.1") < 0)
        assertTrue(UpdateChecker.compare("1.0.0", "0.99.99") > 0)
    }
}
