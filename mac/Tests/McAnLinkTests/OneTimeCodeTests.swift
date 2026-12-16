import Testing
@testable import McAnLink

@Suite struct OneTimeCodeTests {
    @Test func commonMessages() {
        #expect(OneTimeCode.find(in: "G-482913 is your Google verification code.") == "482913")
        #expect(OneTimeCode.find(in: "Your OTP for txn of Rs 1500 is 7731. Do not share.") == "7731")
        #expect(OneTimeCode.find(in: "Use 123 456 to sign in to WhatsApp") == "123456")
        #expect(OneTimeCode.find(in: "Your Microsoft security code is 90817265") == "90817265")
        #expect(OneTimeCode.find(in: "Login code: K7Q2XM") == "K7Q2XM")
    }

    @Test func ignoresOrdinaryText() {
        #expect(OneTimeCode.find(in: "Lunch at 1230? See you there") == nil)
        #expect(OneTimeCode.find(in: "Your order 55821 has shipped") == nil)
        #expect(OneTimeCode.find(in: "Security update for 2025 is ready") == nil)
    }
}
