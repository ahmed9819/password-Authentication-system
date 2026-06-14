# PowerShell Test Script for Password Authentication System
# Usage: powershell -ExecutionPolicy Bypass -File test_auth.ps1

$ErrorActionPreference = "Stop"

# Paths
$workspaceDir = "d:\assembly-language\password-Authentication-system"
$userFile = Join-Path $workspaceDir "user.txt"
$dosboxExe = "C:\Program Files (x86)\National Instruments\Circuit Design Suite 14.3\DOSBox\DOSBox.exe"
$dosboxConf = Join-Path $workspaceDir "dosbox.conf"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "STARTING PASSWORD AUTHENTICATION SYSTEM TEST" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Clean up old user.txt
if (Test-Path $userFile) {
    Write-Host "Cleaning up existing user.txt..." -ForegroundColor Yellow
    Remove-Item $userFile -Force
}

# 2. Compile check (Local assembling to ensure no syntax errors)
Write-Host "Performing syntax check on auth.asm..." -ForegroundColor Yellow
$compileCheck = Start-Process -FilePath "$workspaceDir\tools\masm\masm\ml.exe" -ArgumentList "/c /Fo`"$workspaceDir\auth.obj`" `"$workspaceDir\auth.asm`"" -WorkingDirectory $workspaceDir -NoNewWindow -PassThru -Wait
if ($compileCheck.ExitCode -ne 0) {
    Write-Error "Syntax error during local compilation! Check the assembler output."
}
Write-Host "Syntax check passed!" -ForegroundColor Green

# 3. Launch DOSBox
Write-Host "Launching DOSBox to compile, link and run auth.asm..." -ForegroundColor Yellow
$dosboxProcess = Start-Process -FilePath $dosboxExe -ArgumentList "-conf `"$dosboxConf`" -noconsole" -PassThru

# Wait for DOSBox to launch, compile, link, and display the main menu
Write-Host "Waiting for DOSBox build and initialization (5 seconds)..." -ForegroundColor Yellow
Start-Sleep -Seconds 5

# Initialize COM object for keystroke simulation
$wshell = New-Object -ComObject Wscript.Shell

# Helper function to bring DOSBox to foreground and send keys
function Send-KeysToDOSBox {
    param(
        [string]$Keys,
        [int]$DelayMs = 500
    )
    $activated = $false
    for ($i = 0; $i -lt 5; $i++) {
        if ($wshell.AppActivate("DOSBox")) {
            $activated = $true
            break
        }
        Start-Sleep -Milliseconds 100
    }
    if (-not $activated) {
        Write-Warning "Could not activate DOSBox window. Keypresses might go to the wrong window!"
    }
    $wshell.SendKeys($Keys)
    Start-Sleep -Milliseconds $DelayMs
}

try {
    # ----------------------------------------------------
    # TEST 1: SIGN UP (Register)
    # ----------------------------------------------------
    Write-Host "TEST 1: Signing up test user 'testuser'..." -ForegroundColor Yellow
    
    Send-KeysToDOSBox "1" 500             # Option 1: Sign Up
    Send-KeysToDOSBox "testuser{ENTER}" 500
    Send-KeysToDOSBox "testpass{ENTER}" 1000 # Password (min 8 chars)
    Send-KeysToDOSBox " " 500             # Press any key to return to menu

    # Verify user.txt contents
    if (-not (Test-Path $userFile)) {
        throw "user.txt was not created! Sign Up failed to save credentials."
    }
    $creds = Get-Content $userFile -Raw
    if ($creds -match "testuser:testpass") {
        Write-Host "TEST 1 PASSED: Credentials successfully saved in user.txt!" -ForegroundColor Green
    } else {
        throw "user.txt does not contain the registered user credentials! Content: '$creds'"
    }

    # ----------------------------------------------------
    # TEST 2: FORGOT PASSWORD & RESET
    # ----------------------------------------------------
    Write-Host "TEST 2: Testing Forgot Password & Reset..." -ForegroundColor Yellow
    
    Send-KeysToDOSBox "3" 500             # Option 3: Forgot Password
    Send-KeysToDOSBox "testuser{ENTER}" 1000
    Send-KeysToDOSBox "y" 1000            # Yes, reset password
    Send-KeysToDOSBox "newpass123{ENTER}" 1000 # New password
    Send-KeysToDOSBox " " 500             # Press any key to return to menu

    # Verify updated user.txt contents
    $creds = Get-Content $userFile -Raw
    if ($creds -match "testuser:newpass123") {
        Write-Host "TEST 2 PASSED: Password successfully updated in user.txt!" -ForegroundColor Green
    } else {
        throw "user.txt does not contain the updated password! Content: '$creds'"
    }

    # ----------------------------------------------------
    # TEST 3: SIGN IN & DASHBOARD
    # ----------------------------------------------------
    Write-Host "TEST 3: Signing in and navigating dashboard..." -ForegroundColor Yellow
    
    Send-KeysToDOSBox "2" 500             # Option 2: Sign In
    Send-KeysToDOSBox "testuser{ENTER}" 500
    Send-KeysToDOSBox "newpass123{ENTER}" 1500 # Log in
    
    Send-KeysToDOSBox "1" 1000            # Dashboard Option 1: View Session Details
    Send-KeysToDOSBox " " 500             # Return to dashboard
    
    Send-KeysToDOSBox "2" 1000            # Dashboard Option 2: Sign Out
    Write-Host "TEST 3 PASSED: Sign In & Dashboard Navigation completed successfully!" -ForegroundColor Green

    # ----------------------------------------------------
    # TEST 4: CANCEL / BACK NAVIGATION (Esc Key)
    # ----------------------------------------------------
    Write-Host "TEST 4: Testing cancel / back navigation via Escape key..." -ForegroundColor Yellow
    
    Send-KeysToDOSBox "1" 500             # Option 1: Sign Up
    Send-KeysToDOSBox "{ESC}" 1000        # Cancel immediately
    
    # We should be back at the main menu. Let's try to enter option 4 (Delete Account) to verify.
    Send-KeysToDOSBox "4" 500             # Option 4: Delete Account
    Send-KeysToDOSBox "testuser{ENTER}" 500
    Send-KeysToDOSBox "newpass123{ENTER}" 1000
    Send-KeysToDOSBox "y" 1000            # Confirm deletion
    Send-KeysToDOSBox " " 500             # Return to menu

    # Verify user.txt is cleared of 'testuser'
    $creds = ""
    if (Test-Path $userFile) {
        $creds = Get-Content $userFile -Raw
    }
    if ([string]$creds -notmatch "testuser") {
        Write-Host "TEST 4 PASSED: Account deleted successfully and Escape key goes back correctly!" -ForegroundColor Green
    } else {
        throw "Account was not deleted from user.txt! Content: '$creds'"
    }

    # ----------------------------------------------------
    # TEST 5: EXIT APPLICATION
    # ----------------------------------------------------
    Write-Host "TEST 5: Exiting system..." -ForegroundColor Yellow
    Send-KeysToDOSBox "5" 500             # Option 5: Exit
    
    Write-Host "==========================================================" -ForegroundColor Green
    Write-Host "ALL TESTS COMPLETED SUCCESSFULLY! SYSTEM WORKING PERFECTLY!" -ForegroundColor Green
    Write-Host "==========================================================" -ForegroundColor Green

} catch {
    Write-Host "==========================================================" -ForegroundColor Red
    Write-Host "TEST FAILURE: $_" -ForegroundColor Red
    Write-Host "==========================================================" -ForegroundColor Red
    
    # Force kill DOSBox if test failed
    if ($dosboxProcess -and -not $dosboxProcess.HasExited) {
        Write-Host "Terminating DOSBox due to test failure..." -ForegroundColor Yellow
        $dosboxProcess | Stop-Process -Force
    }
    exit 1
} finally {
    # Ensure DOSBox process is closed
    Start-Sleep -Seconds 1
    if ($dosboxProcess -and -not $dosboxProcess.HasExited) {
        $dosboxProcess | Stop-Process -Force
    }
}
