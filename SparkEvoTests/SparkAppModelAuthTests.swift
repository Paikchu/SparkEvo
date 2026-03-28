import Auth
import Testing
@testable import SparkEvo

@MainActor
struct SparkAppModelAuthTests {

    @Test func awaitingCodeSupportsEmailAndSignupVerificationTypes() {
        let types = SparkAppModel.emailOTPVerificationTypes(
            for: .awaitingCode(email: "tester@sparking.app")
        )

        #expect(types == [.email, .signup])
    }

    @Test func signedOutDefaultsToEmailVerificationType() {
        let types = SparkAppModel.emailOTPVerificationTypes(for: .signedOut)

        #expect(types == [.email])
    }
}
