//
//  ViewController.swift
//  Vuzix Refined
//
//  Created by Daniel Jung on 11/11/24.
//

import UIKit
import UltraliteSDK

class ViewController: UltraliteBaseViewController {
    private var textHandle: Int?
    private var tapTextHandle: Int?
    private var autoScroller: ScrollLayout.AutoScroller?
    private var currentLayout: Ultralite.Layout?
    private var currentDeckList: [String] = []  // Store deck list
    private var isLoggingIn = false  // Add this property to track login state

    
    internal var apiClient: AnkiAPIClient!
    private var currentCardText: String?
    private var isAnswerRevealed = false
    private var deckCounter: Int = 1

    private struct AnkiCredentials {
        let email: String
        let password: String
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        displayTimeout = 0
        maximumNumTaps = 1
        apiClient = AnkiAPIClient(baseURL: "https://ankiweb-api.onrender.com")
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidEnterBackground),
            name: UIScene.didEnterBackgroundNotification,
            object: nil
        )
    }
    
    @objc func applicationDidEnterBackground() {
        Task {
            await apiClient.cleanup()
        }
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    
    private func formatDeckDisplay() -> String {
        let deckListText = currentDeckList.enumerated()
            .map { "\($0 + 1). \($1)" }
            .joined(separator: "\n")
        return "Available decks:\n\(deckListText)\nCurrent selection: \(deckCounter)"
    }

    
    override func onAppLeave() {
        stopControl()
    }
    
    @IBAction func showPicker() {
        showPairingPicker()
    }
    
    func startControl(device: Ultralite, layout: Ultralite.Layout) -> Bool {
        if currentLayout != layout {
            currentLayout = layout
            return device.requestControl(layout: layout, timeout: displayTimeout, hideStatusBar: false)
        }
        
        return true
    }

    
    override var keyCommands: [UIKeyCommand]? {
        return [
            UIKeyCommand(input: "E", modifierFlags: [], action: #selector(E_Pressed)),
            UIKeyCommand(input: "C", modifierFlags: [], action: #selector(C_Pressed)),
            UIKeyCommand(input: "F", modifierFlags: [], action: #selector(F_Pressed)),
            UIKeyCommand(input: "D", modifierFlags: [], action: #selector(D_Pressed)),
            
            UIKeyCommand(input: "I", modifierFlags: [], action: #selector(I_Pressed)),
            UIKeyCommand(input: "H", modifierFlags: [], action: #selector(H_Pressed)),
            UIKeyCommand(input: "G", modifierFlags: [], action: #selector(G_Pressed)),
            UIKeyCommand(input: "J", modifierFlags: [], action: #selector(J_Pressed)),

            UIKeyCommand(input: "N", modifierFlags: [], action: #selector(N_Pressed)),
            UIKeyCommand(input: "O", modifierFlags: [], action: #selector(O_Pressed)),

            UIKeyCommand(input: "null", modifierFlags: [], action: #selector(null_Pressed)),
            UIKeyCommand(input: "S", modifierFlags: [], action: #selector(S_Pressed)),

            UIKeyCommand(input: "K", modifierFlags: [], action: #selector(K_Pressed)),
            UIKeyCommand(input: "L", modifierFlags: [], action: #selector(L_Pressed)),
            UIKeyCommand(input: "M", modifierFlags: [], action: #selector(M_Pressed)),
            UIKeyCommand(input: "R", modifierFlags: [], action: #selector(R_Pressed)),
        ]
    }
    
    @objc private func E_Pressed() {
        // Show answer AND rate Good (3)
        Task {
            do {
                // Check card state first
                let stateResponse = try await apiClient.getCardState()
                
                if stateResponse.isQuestionState {
                    // We're in question state, show answer
                    print("📝 Showing answer...")
                    let answerResponse = try await apiClient.revealAnswer()
                    displayOnGlasses(answerResponse.answerText ?? "No answer available")
                } else {
                    // We're in answer state, rate as Good (3)
                    print("⭐️ Rating as Good...")
                    let ratingResponse = try await apiClient.rateCard(rating: 3)
                    if let nextCard = ratingResponse.nextCard {
                        if nextCard.hasNext {
                            displayOnGlasses(nextCard.text ?? "No card text available")
                        } else {
                            displayOnGlasses("Review complete!")
                        }
                    }
                }
            } catch {
                print("❌ Error: \(error)")
                displayOnGlasses("Error: \(error.localizedDescription)")
            }
        }
//        displayKeyPressOnGlasses("E")

    }
    @objc private func C_Pressed() {
        rateCurrentCard(rating: 4)
//        displayKeyPressOnGlasses("C")

    }
    @objc private func F_Pressed() {
        rateCurrentCard(rating: 1)
//        displayKeyPressOnGlasses("F")
    }
    @objc private func D_Pressed() {
        rateCurrentCard(rating: 2)
//        displayKeyPressOnGlasses("D")
    }

    @objc private func I_Pressed() {
//        displayKeyPressOnGlasses("I")
    }
    @objc private func H_Pressed() {
//        displayKeyPressOnGlasses("H")
    }
    @objc private func G_Pressed() {
        guard let device = UltraliteManager.shared.currentDevice else {
            print("❌ No connected device")
            return
        }
        
        if !startControl(device: device, layout: .canvas) {
            print("❌ Failed to gain control")
            return
        }
        
        let color = UIColor.white.cgColor
        device.canvas.drawRect(x: 0, y: 0,
                              width: device.canvas.WIDTH,
                              height: device.canvas.HEIGHT,
                              cornerRadius: 0,
                              borderWidth: 2,
                              borderColor: color,
                              fillColor: nil)
        
        device.canvas.commit()
    }

    @objc private func J_Pressed() {
//        displayKeyPressOnGlasses("J")
    }

    @objc private func N_Pressed() {
        // Select deck using counter and get first card
        Task {
            do {
                print("🎯 Attempting to select deck \(deckCounter)")
                let selectedDeck = try await apiClient.selectDeck(selector: deckCounter)
                print("✅ Successfully selected deck: \(selectedDeck)")
                displayOnGlasses("Selected deck: \(selectedDeck)")
                
                // Add a small delay
                try await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
                
                print("📖 Getting first card...")
                let cardResponse = try await apiClient.getCardText()
                print("📝 Card response: \(cardResponse)")
                
                if let cardText = cardResponse.cardText {
                    print("📝 Displaying card text: \(cardText)")
                    displayOnGlasses(cardText)
                } else {
                    print("⚠️ No card text available")
                    displayOnGlasses("No card text available")
                }
            } catch let error as AnkiAPIError {
                print("❌ AnkiAPI Error: \(error)")
                displayOnGlasses("Error: \(error)")
            } catch {
                print("❌ Unexpected error: \(error)")
                print("Error details: \(error.localizedDescription)")
                if let nsError = error as NSError? {
                    print("Domain: \(nsError.domain)")
                    print("Code: \(nsError.code)")
                    print("User Info: \(nsError.userInfo)")
                }
                displayOnGlasses("Error: \(error.localizedDescription)")
            }
        }
//        displayKeyPressOnGlasses("N")
    }
    @objc private func O_Pressed() {
        // Only attempt to close if we have an active session
        if let sessionId = apiClient.sessionId {
            Task {
                do {
                    print("🔄 Closing session: \(sessionId)")
                    let response = try await apiClient.closeSession(sessionId: sessionId)
                    displayOnGlasses("Session closed: \(response.message)")
                    print("✅ Session closed successfully")
                } catch {
                    print("❌ Error closing session: \(error)")
                    displayOnGlasses("Error closing session")
                }
            }
        } else {
            print("ℹ️ No active session to close")
            displayOnGlasses("No active session")
        }
    }

    @objc private func null_Pressed() {
//        displayKeyPressOnGlasses("null")
    }
    @objc private func S_Pressed() {
        // Prevent multiple concurrent login attempts
        guard !isLoggingIn else {
            print("ℹ️ Login already in progress")
            return
        }
        
        // Check if already logged in
        if apiClient.sessionId != nil {
            print("ℹ️ Active session exists, fetching decks...")
            refreshDeckList()
            return
        }

        guard let credentials = loadAnkiCredentials() else {
            print("❌ Missing Anki credentials. Add Vuzix Refined/Credentials.plist from Credentials.example.plist.")
            displayOnGlasses("Missing credentials")
            return
        }
        
        // Start login process
        isLoggingIn = true
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            Task {
                do {
                    print("🔑 Starting login process...")
                    let sessionId = try await self.apiClient.login(
                        email: credentials.email,
                        password: credentials.password
                    )
                    print("✅ Login successful with session ID: \(sessionId)")
                    
                    try await Task.sleep(nanoseconds: 3_000_000_000)
                    self.refreshDeckList()
                } catch {
                    print("❌ Login error: \(error)")
                    self.displayOnGlasses("Error: Unable to log in. Please try again.")
                }
                self.isLoggingIn = false
            }
        }
    }

    private func loadAnkiCredentials() -> AnkiCredentials? {
        guard let url = Bundle.main.url(forResource: "Credentials", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let values = plist as? [String: String],
              let email = values["AnkiEmail"]?.trimmingCharacters(in: .whitespacesAndNewlines),
              let password = values["AnkiPassword"]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !email.isEmpty,
              !password.isEmpty else {
            return nil
        }

        return AnkiCredentials(email: email, password: password)
    }
    
    private func refreshDeckList() {
        Task {
            do {
                print("📚 Fetching decks...")
                let decks = try await apiClient.getDecks()
                currentDeckList = decks
                print("Found decks: \(decks)")
                displayOnGlasses(formatDeckDisplay())
            } catch {
                print("❌ Error fetching decks: \(error)")
                displayOnGlasses("Error refreshing decks. Please try again.")
            }
        }
    }


    @objc private func K_Pressed() {
//        displayKeyPressOnGlasses("K")
    }
    @objc private func L_Pressed() {
        deckCounter += 1
        if !currentDeckList.isEmpty {
            displayOnGlasses(formatDeckDisplay())
        }
    }
    @objc private func M_Pressed() {
//        displayKeyPressOnGlasses("M")
    }
    @objc private func R_Pressed() {
        if deckCounter > 1 {
            deckCounter -= 1
            if !currentDeckList.isEmpty {
                displayOnGlasses(formatDeckDisplay())
            }
        }
    }

    private func rateCurrentCard(rating: Int) {
        Task {
            do {
                print("⭐️ Rating card with value: \(rating)")
                let response = try await apiClient.rateCard(rating: rating)
                print("✅ Card rated successfully")
                if let nextCard = response.nextCard {
                    if nextCard.hasNext {
                        currentCardText = nextCard.text
                        displayOnGlasses(nextCard.text ?? "No card text available")
                        print("📝 Next card loaded")
                    } else {
                        displayOnGlasses("Review complete!")
                        print("🎉 Review complete")
                    }
                }
            } catch {
                print("❌ Error in rateCurrentCard:")
                print("Error details: \(error)")
                print("Localized description: \(error.localizedDescription)")
                if let nsError = error as NSError? {
                    print("Domain: \(nsError.domain)")
                    print("Code: \(nsError.code)")
                    print("User Info: \(nsError.userInfo)")
                }
                displayOnGlasses("Error rating card: \(error.localizedDescription)")
            }
        }
    }

    private func displayOnGlasses(_ text: String) {
        guard let device = UltraliteManager.shared.currentDevice else {
            print("❌ Display Error: No connected device")
            return
        }
        
        if !startControl(device: device, layout: .canvas) {
            print("❌ Display Error: Unable to gain control")
            return
        }
        
        // Clear any existing text
        device.canvas.clear(shouldClearBackground: false)
        
        self.textHandle = device.canvas.createText(
            text: text,
            textAlignment: .center,
            textColor: .white,
            anchor: .bottomCenter,
            xOffset: 0,
            yOffset: 200,  // Increased offset from bottom
            width: device.canvas.WIDTH,
            height: device.canvas.HEIGHT,
            wrapMode: .wrap
        )
        
        device.canvas.commit()
    }

    // This function displays the pressed key on the Vuzix glasses
    private func displayKeyPressOnGlasses(_ key: String) {
        guard let device = UltraliteManager.shared.currentDevice else {
            print("ERROR: No connected device.")
            return
        }
        
        if !startControl(device: device, layout: .canvas) {
            print("ERROR: Unable to gain control")
            return
        }
        
        // Clear any existing text
        device.canvas.clear(shouldClearBackground: false)
        
        self.textHandle = device.canvas.createText(
            text: "Key Pressed: \(key)",
            textAlignment: .center,
            textColor: .white,
            anchor: .bottomCenter,
            xOffset: 0,
            yOffset: 40,
            width: device.canvas.WIDTH,
            height: device.canvas.HEIGHT,
            wrapMode: .wrap
        )
        device.canvas.commit()
    }

    
}



extension ViewController: AutoScrollerDelegate {
    
    func done() {
        autoScroller?.clear()
        autoScroller = nil
    }
}


/*
 
< = E
 ^ = C
 > = F
 v = D
 
 Y = I
 X = H
 A = G
 B = J
 
 - = K
 + = O
 
 star = null
 heart = S
 
 L = K
 L2 = L
 R = M
 R2 = R
 
 */
