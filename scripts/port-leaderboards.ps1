# PowerShell script to help port GlobalLeaderboards using rbx-rojo
# Usage: .\scripts\port-leaderboards.ps1 -RbxmPath "path\to\GlobalLeaderboards.rbxm"

param(
    [Parameter(Mandatory=$true)]
    [string]$RbxmPath,
    
    [string]$OutputPath = "src/ui/GlobalLeaderboards"
)

Write-Host "=== GlobalLeaderboards Port Script ===" -ForegroundColor Cyan

# Check if rbx-rojo is installed
$rbxRojoInstalled = $false
try {
    $null = Get-Command rbx-rojo -ErrorAction Stop
    $rbxRojoInstalled = $true
    Write-Host "✓ rbx-rojo found" -ForegroundColor Green
} catch {
    Write-Host "✗ rbx-rojo not found" -ForegroundColor Red
    Write-Host ""
    Write-Host "To install rbx-rojo:" -ForegroundColor Yellow
    Write-Host "  npm install -g rbx-rojo" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Or use Method 1 (Rojo Plugin) from PORT_GLOBALLEADERBOARDS.md" -ForegroundColor Yellow
    exit 1
}

# Check if input file exists
if (-not (Test-Path $RbxmPath)) {
    Write-Host "✗ File not found: $RbxmPath" -ForegroundColor Red
    exit 1
}

Write-Host "✓ Input file found: $RbxmPath" -ForegroundColor Green

# Create output directory if it doesn't exist
if (-not (Test-Path $OutputPath)) {
    New-Item -ItemType Directory -Path $OutputPath -Force | Out-Null
    Write-Host "✓ Created output directory: $OutputPath" -ForegroundColor Green
}

# Convert using rbx-rojo
Write-Host ""
Write-Host "Converting to Rojo format..." -ForegroundColor Cyan
try {
    rbx-rojo convert $RbxmPath $OutputPath
    Write-Host "✓ Conversion complete!" -ForegroundColor Green
} catch {
    Write-Host "✗ Conversion failed: $_" -ForegroundColor Red
    exit 1
}

# Check results
Write-Host ""
Write-Host "=== Conversion Results ===" -ForegroundColor Cyan
Get-ChildItem -Path $OutputPath -Recurse | ForEach-Object {
    $relativePath = $_.FullName.Replace((Get-Location).Path + "\", "")
    Write-Host "  $relativePath" -ForegroundColor Gray
}

Write-Host ""
Write-Host "=== Next Steps ===" -ForegroundColor Cyan
Write-Host "1. Review the exported files in $OutputPath" -ForegroundColor Yellow
Write-Host "2. Rename script files to .client.luau if needed" -ForegroundColor Yellow
Write-Host "3. Update script paths to use :WaitForChild()" -ForegroundColor Yellow
Write-Host "4. Run 'rojo serve' and sync with Studio" -ForegroundColor Yellow
Write-Host "5. Test the UI in-game" -ForegroundColor Yellow
Write-Host ""
Write-Host "See PORT_GLOBALLEADERBOARDS.md for detailed instructions" -ForegroundColor Gray

