# finalproject

A new Flutter project.

## Getting Started

### Run Flutter from VS Code

1. Open this folder in VS Code with the Flutter extension installed.
2. In **Run and Debug**, choose **Inventory Manager (macOS)** and press the green Run button or **F5** to open a desktop window. VS Code may remember your previously selected profile.

Choose **Inventory Manager (Chrome)** to run in the browser. For iOS, start **iPhone 18 Pro** in Device Hub (Xcode 27) or Simulator (earlier versions) and choose **Inventory Manager (iPhone 18 Pro)**. All three profiles use `lib/main.dart` and the same Firebase project.

The macOS build initializes Firebase. Desktop sign-in requires an Apple development signing identity and the Keychain Sharing capability.

### Manager signup codes

1. Deploy the Realtime Database rules with `firebase deploy --only database --project finalprojectdatabase-58eab`.
2. Generate a private code with `openssl rand -hex 16`. In **Realtime Database → Data**, add a child under `managerSignupCodes` using the code as the key. Give it an `expiresAt` number containing a future Unix timestamp in milliseconds. The app adds `redeemedBy` when the code is used.
3. Select **Manager**, choose **Create an account**, and enter the code with your email and password. Each code expires and can be redeemed once. Keep codes out of source control.

Select **Staff** to register without a code. At login, choose the role assigned to your account. Managers can change other users' roles from **Manage user permissions**.

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
