//
//  AnkiAPIClient.swift
//  Vuzix Refined
//
//  Created by Daniel Jung on 11/12/24.
//

import Foundation

enum AnkiAPIError: Error {
    case invalidURL
    case networkError(Error)
    case invalidResponse
    case sessionNotFound
    case apiError(String)
}

class AnkiAPIClient {
    private let baseURL: String
    private(set) var sessionId: String?
    private let defaults = UserDefaults.standard

    init(baseURL: String = "https://ankiweb-api.onrender.com") {
        self.baseURL = baseURL
    }
    
    // MARK: - API Methods
    
    func cleanupBeforeLogin() async throws {
        // Check for any stored session ID
        if let existingSessionId = defaults.string(forKey: "LastAnkiSession") {
            print("🧹 Found existing session, attempting cleanup: \(existingSessionId)")
            do {
                let response = try await closeSession(sessionId: existingSessionId)
                print("🧹 Cleanup response: \(response.message)")
            } catch {
                print("⚠️ Cleanup of old session failed, but continuing: \(error)")
            }
        }
    }

    
    // Add closeSession to the main class instead of an extension
    func closeSession(sessionId: String) async throws -> CloseSessionResponse {
        print("🔄 Closing session: \(sessionId)")
        let data = try await makeRequest(
            endpoint: "/close-session/\(sessionId)",
            method: "POST"
        )
        
        let response = try JSONDecoder().decode(CloseSessionResponse.self, from: data)
        
        if response.success {
            // Clear stored session if it matches
            if sessionId == self.sessionId {
                self.sessionId = nil
            }
            defaults.removeObject(forKey: "LastAnkiSession")
            print("✅ Successfully closed and cleaned up session")
        }
        
        return response
    }

    func cleanup() async {
        if let sessionId = self.sessionId {
            print("🧹 Performing cleanup for session: \(sessionId)")
            do {
                let response = try await closeSession(sessionId: sessionId)
                print("🧹 Cleanup completed: \(response.message)")
            } catch {
                print("⚠️ Cleanup failed: \(error)")
            }
        }
    }

    
    func login(email: String, password: String) async throws -> String {
        // First try to cleanup any existing sessions
        try await cleanupBeforeLogin()
        
        print("🔄 Starting new login request...")
        let body = [
            "email": email,
            "password": password,
            "headless": true
        ] as [String: Any]
        
        let data = try await makeRequest(
            endpoint: "/login",
            method: "POST",
            body: body
        )
        
        let response = try JSONDecoder().decode(LoginResponse.self, from: data)
        
        guard response.success,
              let sessionId = response.sessionId else {
            throw AnkiAPIError.apiError(response.message)
        }
        
        // Store the new session ID
        self.sessionId = sessionId
        defaults.set(sessionId, forKey: "LastAnkiSession")
        
        print("✅ Login successful, new session ID stored: \(sessionId)")
        return sessionId
    }

    func getDecks() async throws -> [String] {
        guard let sessionId = sessionId else {
            print("❌ No session ID found when trying to get decks")
            throw AnkiAPIError.sessionNotFound
        }
        
        print("🔍 Attempting to get decks with session ID: \(sessionId)")
        
        let data = try await makeRequest(
            endpoint: "/decks/\(sessionId)",
            method: "GET"
        )
        
        do {
            let response = try JSONDecoder().decode(DeckListResponse.self, from: data)
            print("📦 Raw deck response: \(response)")
            
            guard response.success else {
                print("❌ API returned success: false")
                throw AnkiAPIError.apiError(response.message)
            }
            
            print("✅ Successfully retrieved \(response.decks.count) decks")
            return response.decks
        } catch let decodingError {
            print("❌ Decoding error: \(decodingError)")
            if let responseString = String(data: data, encoding: .utf8) {
                print("📄 Raw response data: \(responseString)")
            }
            throw AnkiAPIError.invalidResponse
        }
    }


    func selectDeck(selector: Int) async throws -> String {
        print("🎲 Starting deck selection for position: \(selector)")
        guard let sessionId = sessionId else {
            print("❌ No session ID found")
            throw AnkiAPIError.sessionNotFound
        }
        
        let body = ["selector": selector]
        
        do {
            let data = try await makeRequest(
                endpoint: "/select-deck/\(sessionId)",
                method: "POST",
                body: body
            )
            
            print("📦 Received deck selection response data")
            if let responseString = String(data: data, encoding: .utf8) {
                print("Raw response: \(responseString)")
            }
            
            let response = try JSONDecoder().decode(DeckSelectionResponse.self, from: data)
            print("Decoded response: success=\(response.success), message=\(response.message), selectedDeck=\(String(describing: response.selectedDeck))")
            
            guard response.success,
                  let selectedDeck = response.selectedDeck else {
                print("❌ Deck selection failed: \(response.message)")
                throw AnkiAPIError.apiError("Failed to select deck")
            }
            
            print("✅ Successfully selected deck: \(selectedDeck)")
            return selectedDeck
            
        } catch let decodingError as DecodingError {
            print("❌ JSON Decoding error: \(decodingError)")
            throw AnkiAPIError.invalidResponse
        } catch {
            print("❌ Other error during deck selection: \(error)")
            throw error
        }
    }
    func getCardText() async throws -> CardTextResponse {
        print("📝 Starting to get card text")
        guard let sessionId = sessionId else {
            print("❌ No session ID found")
            throw AnkiAPIError.sessionNotFound
        }
        
        do {
            let data = try await makeRequest(
                endpoint: "/card-text/\(sessionId)",
                method: "GET"
            )
            
            print("📦 Received card text response data")
            if let responseString = String(data: data, encoding: .utf8) {
                print("Raw response: \(responseString)")
            }
            
            let response = try JSONDecoder().decode(CardTextResponse.self, from: data)
            print("Decoded response: success=\(response.success), cardType=\(response.cardType), cardText=\(String(describing: response.cardText))")
            
            guard response.success else {
                print("❌ Card text retrieval failed: \(response.message)")
                throw AnkiAPIError.apiError("Failed to get card text")
            }
            
            print("✅ Successfully got card text")
            return response
            
        } catch let decodingError as DecodingError {
            print("❌ JSON Decoding error: \(decodingError)")
            throw AnkiAPIError.invalidResponse
        } catch {
            print("❌ Other error getting card text: \(error)")
            throw error
        }
    }
    
    func getCardState() async throws -> CardStateResponse {
        guard let sessionId = sessionId else {
            throw AnkiAPIError.sessionNotFound
        }
        
        let data = try await makeRequest(
            endpoint: "/card-state/\(sessionId)",
            method: "GET"
        )
        
        let response = try JSONDecoder().decode(CardStateResponse.self, from: data)
        print("Card state: \(response.isQuestionState ? "Question" : "Answer")")
        
        return response
    }


    
    func revealAnswer() async throws -> AnswerResponse {
        guard let sessionId = sessionId else {
            throw AnkiAPIError.sessionNotFound
        }
        
        let data = try await makeRequest(
            endpoint: "/reveal-answer/\(sessionId)",
            method: "POST"
        )
        
        guard let response = try? JSONDecoder().decode(AnswerResponse.self, from: data),
              response.success else {
            throw AnkiAPIError.apiError("Failed to reveal answer")
        }
        
        return response
    }
    
    func rateCard(rating: Int) async throws -> RatingResponse {
        guard let sessionId = sessionId else {
            throw AnkiAPIError.sessionNotFound
        }
        
        let body = ["rating": rating]
        
        let data = try await makeRequest(
            endpoint: "/rate-card/\(sessionId)",
            method: "POST",
            body: body
        )
        
        guard let response = try? JSONDecoder().decode(RatingResponse.self, from: data),
              response.success else {
            throw AnkiAPIError.apiError("Failed to rate card")
        }
        
        return response
    }
    
    // MARK: - Helper Methods
    
    private func makeRequest(
        endpoint: String,
        method: String,
        body: [String: Any]? = nil
    ) async throws -> Data {
        guard let url = URL(string: baseURL + endpoint) else {
            let error = "Invalid URL: \(baseURL + endpoint)"
            print("❌ URL Error: \(error)")
            throw AnkiAPIError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = method
        
        if let body = body {
            do {
                request.httpBody = try JSONSerialization.data(withJSONObject: body)
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                print("📤 Request to \(endpoint):")
                print("Body: \(body)")
            } catch {
                print("❌ JSON Serialization Error: \(error)")
                throw AnkiAPIError.networkError(error)
            }
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse {
                print("📡 Response from \(endpoint):")
                print("Status Code: \(httpResponse.statusCode)")
                
                if let responseString = String(data: data, encoding: .utf8) {
                    print("Response Data: \(responseString)")
                }
            }
            
            return data
        } catch {
            print("❌ Network Error: \(error)")
            throw AnkiAPIError.networkError(error)
        }
    }
}

// MARK: - Response Models

struct LoginResponse: Codable {
    let success: Bool
    let message: String
    let sessionId: String?
    
    private enum CodingKeys: String, CodingKey {
        case success
        case message
        case sessionId = "session_id"
    }
}

struct DeckListResponse: Codable {
    let success: Bool
    let message: String
    let decks: [String]
    
    // No CodingKeys needed as names match
}

struct DeckSelectionResponse: Codable {
    let success: Bool
    let message: String
    let selectedDeck: String?
    
    private enum CodingKeys: String, CodingKey {
        case success
        case message
        case selectedDeck = "selected_deck"
    }
}

struct CardTextResponse: Codable {
    let success: Bool
    let message: String
    let cardType: String
    let cardText: String?
    let additionalInfo: [String: String]?
    
    private enum CodingKeys: String, CodingKey {
        case success
        case message
        case cardType = "card_type"
        case cardText = "card_text"
        case additionalInfo = "additional_info"
    }
}

struct CardStateResponse: Codable {
    let success: Bool
    let isQuestionState: Bool
    let message: String
    
    private enum CodingKeys: String, CodingKey {
        case success
        case isQuestionState = "is_question_state"
        case message
    }
}


struct AnswerResponse: Codable {
    let success: Bool
    let message: String
    let cardType: String
    let answerText: String?
    let missedQuestions: String?
    let extraInformation: String?
    let buttonRevealed: Bool
    let additionalInfo: [String: String]?
    
    private enum CodingKeys: String, CodingKey {
        case success
        case message
        case cardType = "card_type"
        case answerText = "answer_text"
        case missedQuestions = "missed_questions"
        case extraInformation = "extra_information"
        case buttonRevealed = "button_revealed"
        case additionalInfo = "additional_info"
    }
}

struct RatingResponse: Codable {
    let success: Bool
    let message: String
    let cardType: String?
    let nextCard: NextCard?
    
    private enum CodingKeys: String, CodingKey {
        case success
        case message
        case cardType = "card_type"
        case nextCard = "next_card"
    }
    
    struct NextCard: Codable {
        let text: String?
        let hasNext: Bool
        let additionalInfo: [String: String]?
        
        private enum CodingKeys: String, CodingKey {
            case text
            case hasNext = "has_next"
            case additionalInfo = "additional_info"
        }
    }
}

struct CloseSessionResponse: Codable {
    let success: Bool
    let message: String
}
