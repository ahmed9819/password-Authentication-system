# Assembly Password Authentication System (GUI + File Storage)

A complete **8086 Assembly Language Application** implementing a secure password authentication system. It features a text-based graphical interface (GUI), persistent file storage, input validation, and password masking. Compatible with **EMU8086**, **MASM**, and **TASM** (16-bit DOS real-mode).

---

## 🔷 Features Implemented

1. **Text-based GUI Interface**:
   - Structured screen design using clear color schemes (Blue background / White text).
   - Centered window headers with double-line borders (`╔════╗` CP437 box-drawing characters).
   - Single-keypress menu selection (instant menu branching).

2. **Sign Up (Registration)**:
   - Form-based entry for Username and Password.
   - **Password Validation**: Enforces a minimum length of **8 characters**.
   - **Username Uniqueness**: Scans `user.txt` to prevent duplicate registrations.
   - Credentials saved to `user.txt` in a standard `username:password` format.

3. **Sign In (Secure Login)**:
   - Prompts for Username and Password.
   - **Password Masking**: Password entry is masked with asterisks (`*****`) for privacy.
   - Restricts login to a maximum of **3 attempts** (with attempts remaining display).
   - Success logs the user into a secure dashboard; failure locks out the user.

4. **Forgot Password (Retrieval & Reset)**:
   - Scans `user.txt` for the requested username.
   - If found, displays the stored password.
   - Offers an option to reset the password directly (requiring length validation and rewriting).

5. **Delete Account**:
   - Prompts for credentials, verifies them, and removes the account record from `user.txt` cleanly.

6. **Exit & Console Restore**:
   - Restores standard DOS console colors (black background, light-gray text) upon exit.

---

## 🔷 Project Structure

| File | Purpose |
| :--- | :--- |
| **`auth.asm`** | Core assembly language source file. |
| **`user.txt`** | Text file automatically created/read to store user credentials. |
| **`dosbox.conf`** | Custom DOSBox configuration to automate building and launching. |
| **`run_app.bat`** | DOS batch script used inside DOSBox to compile and run the executable. |
| **`test_auth.ps1`** | Automated PowerShell script to compile and test the app via simulated keystrokes. |

---

## 🔷 How to Compile & Run

### Method 1: Launch Manually in DOSBox (Recommended)
To compile, link, and run the app manually inside your native DOSBox installation, execute this command in your Windows PowerShell terminal:

```powershell
Start-Process -FilePath "C:\Program Files (x86)\National Instruments\Circuit Design Suite 14.3\DOSBox\DOSBox.exe" -ArgumentList "-conf d:\assembly-language\password-Authentication-system\dosbox.conf"
```
This automatically mounts your workspace folder, assembles `auth.asm` via `ml.exe`, and starts `auth.exe`.

---

### Method 2: Automated Integration Testing
To run the full suite of automated tests (which compiles the program, opens DOSBox, simulates keyboard inputs for Sign Up, Sign In, Reset Password, and Delete Account, and validates the output), run the following command:

```powershell
powershell -ExecutionPolicy Bypass -File .\test_auth.ps1
```

> [!NOTE]  
> The automated test script performs a **Delete Account** test at the end to clean up the environment, which leaves the `user.txt` file empty when it finishes.

---

### Method 3: Using EMU8086
1. Open **EMU8086**.
2. Load [auth.asm](file:///d:/assembly-language/password-Authentication-system/auth.asm).
3. Click **Compile** or **Emulate**, then click **Run** to start.

---

## 🔷 Troubleshooting & Tips

### 1. Relative Jump Out of Range
Standard 8086 conditional jumps (like `jc` or `je`) have a displacement limit of **-128 to +127 bytes**. If a jump target is too far, the compiler throws a `Relative jump out of range` error. 

The code in `auth.asm` solves this by jumping conditionally over a near unconditional `jmp` instruction, which supports up to 32KB displacement:
```assembly
; Out of range fix example
jnc continue_label
jmp far_target_label
continue_label:
```

### 2. user.txt Shows up Empty in VS Code
If you manually register an account inside DOSBox and then notice `user.txt` is empty in VS Code:
* **VS Code Tab Cache**: Ensure you do not have an empty `user.TXT` tab open in VS Code with unsaved changes. VS Code may overwrite the file back to empty when saving or closing the tab. Close the tab in VS Code before testing.
* **Clean Exit**: Always exit the application using **Option 5 (Exit)** in the menu. This ensures DOSBox cleanly flushes and releases the file handle back to the host filesystem.
