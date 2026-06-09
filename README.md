# Vuzix Refined

Vuzix Refined is an iOS app that displays Anki review content on Vuzix Ultralite smart glasses. It connects to an AnkiWeb automation API, lets you choose a deck, shows card text on the glasses, reveals answers, and submits review ratings through mapped hardware key commands.

## Requirements

- Xcode 16 or newer
- iOS 18 SDK
- A Vuzix Ultralite-compatible device
- Access to an AnkiWeb automation API compatible with the endpoints used by `AnkiAPIClient`

The project uses the Vuzix `UltraliteSDK` Swift package from `https://github.com/Vuzix/UltraliteSDK-releases-iOS`.

## Setup

1. Open `Vuzix Refined.xcodeproj` in Xcode.
2. Copy `Vuzix Refined/Credentials.example.plist` to `Vuzix Refined/Credentials.plist`.
3. Replace `user@example.com` and `your_password` in `Credentials.plist` with your own AnkiWeb credentials.
4. In Xcode, set your development team and a unique bundle identifier before building on a device.
5. Pair the app with your Vuzix device and run the app from Xcode.

`Credentials.plist` is intentionally ignored by Git. Do not commit real AnkiWeb credentials.

## Controls

- `S`: log in or refresh the deck list
- `L` / `R`: move the deck selection up or down
- `N`: select the current deck and load the first card
- `E`: reveal the answer, then rate as Good when already on the answer side
- `F`, `D`, `C`: rate the card with the configured Anki rating values
- `O`: close the active AnkiWeb session

## Security Notes

This app sends AnkiWeb credentials to the configured automation API. Use an API deployment you control and trust. If real credentials were ever committed to Git history, rotate the AnkiWeb password before publishing the repository.
