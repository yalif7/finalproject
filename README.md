# Small Business Inventory Manager

A Flutter app for tracking product quantities and prices. It uses Firebase Authentication for accounts and Realtime Database for inventory and role permissions.

## Getting Started

### Run Flutter from VS Code

1. Open this folder in VS Code with the Flutter extension installed.
2. In **Run and Debug**, choose **Inventory Manager (macOS)** and press the green Run button or **F5** to open a desktop window. VS Code may remember your previously selected profile.

Choose **Inventory Manager (Chrome)** to run in the browser. For iOS, start **iPhone 18 Pro** in Device Hub (Xcode 27) or Simulator (earlier versions) and choose **Inventory Manager (iPhone 18 Pro)**. All three profiles use `lib/main.dart` and the same Firebase project.

The macOS build initializes Firebase. Desktop sign-in requires an Apple development signing identity and the Keychain Sharing capability.

### Manager signup codes

1. Deploy the Realtime Database rules with `firebase deploy --only database --project finalprojectdatabase-58eab`.
2. Generate a private code with `openssl rand -hex 16`. In **Realtime Database → Data**, add a child under `managerSignupCodes` using the code as the key. Give it an `expiresAt` number containing a future Unix timestamp in milliseconds. The app adds `redeemedBy` when the code is used.
3. Select **Manager**, choose **Create an account**, and enter the code with your email and password. Codes expire and are single-use by default. For a reusable demo code, add the Boolean field `reusable: true` to the code record.
4. For private assessment access, create a separate code record with the Boolean fields `reusable: true` and `neverExpires: true`. The permanent reviewer signup code is `c3eb8b7c2bdfa9368006e787999cf2d3`. Delete the code record in Firebase to revoke future signups with it.

Select **Staff** to register without a code. At login, choose the role assigned to your account. Managers can change other users' roles from **Manage user permissions**.
