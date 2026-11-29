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
3. Select **Manager**, choose **Create an account**, and enter the code with your email and password. Each code expires and can be redeemed once. Keep codes out of source control.

Select **Staff** to register without a code. At login, choose the role assigned to your account. Managers can change other users' roles from **Manage user permissions**.

### Live demo walkthrough

1. Run the app on the iPhone simulator or Chrome with an internet connection. Prepare a Manager account and a Staff account. Generate a fresh signup code if you plan to demonstrate Manager registration.
2. Sign in as Manager and add a demo product with a starting quantity of 6. Edit its name or price and check that the inventory summary includes the product.
3. Sign in as Staff in another session. Find the same product and use **Adjust stock** to remove 2 units. Try removing more units than are available to demonstrate validation.
4. Check the Manager session for the updated quantity of 4, the low-stock alert, and the updated summary. Restore the quantity to 5 and verify that the alert clears.
5. Show **Manage user permissions** from the Manager account. If demonstrating a role change, use a disposable account. Delete the demo product through the Manager view and confirm its removal.
