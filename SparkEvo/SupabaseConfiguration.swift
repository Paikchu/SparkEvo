import Foundation
import Supabase

enum SupabaseConfiguration {
    static let projectURL = URL(string: "https://ndejgfdrcesgumtzhlkm.supabase.co")!
    static let publishableKey = "sb_publishable_j8_-RYIddwpu6C8b6osSyQ_ukGZbOw8"
}

enum SupabaseClientProvider {
    static let shared = SupabaseClient(
        supabaseURL: SupabaseConfiguration.projectURL,
        supabaseKey: SupabaseConfiguration.publishableKey
    )
}
