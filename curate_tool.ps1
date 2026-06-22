# ============================================================
# curate_tool.ps1  -  LoRA Training Image Curation Tool
# ============================================================
#
# SETUP:
#   1. Set $BaseDir to the folder containing your generated images.
#      The folder must have outfit subfolders like:
#        BaseDir/
#          mahousyouzyo/   pose01_01.png  pose01_02.png ...
#          seihuku/        pose01_01.png  ...
#          mizugi/         ...
#   2. Set $ExportDir to where approved images should be copied.
#   3. Set $OutfitKeys to match your outfit subfolder names.
#   4. Run: .\curate_tool.ps1
#
# KEYBOARD SHORTCUTS (configurable in $KeyConfig below):
#   Right / Down  : Next image
#   Left  / Up    : Previous image
#   Space         : Toggle APPROVED
#   E             : Soft-delete (moves to .trash, NOT permanent)
#   W             : Undo last delete
#   Enter         : Export all approved images to $ExportDir
#   Escape        : Quit
#
# NOTES:
#   - Deleted images go to $BaseDir/.trash  (not permanently deleted)
#   - APPROVED images are locked from deletion
#   - Press Space again to unapprove before deleting
#   - A red banner appears when the pose/outfit changes
# ============================================================

# ---- USER CONFIG ----
$BaseDir   = "C:\path\to\your\generated_images"   # folder with outfit subfolders
$ExportDir = "C:\path\to\your\approved_images"     # where approved images are copied to
$OutfitKeys = @("mahousyouzyo", "seihuku", "mizugi", "natuhuku", "huyuhuku", "nemaki")
# ---------------------

# ---- KEY CONFIG ----
$KeyConfig = @{
    Next    = "Right"   # Next image     (also: Down - always active)
    Prev    = "Left"    # Previous image (also: Up - always active)
    Approve = "Space"   # Toggle approval
    Export  = "Return"  # Export approved images
    Delete  = "E"       # Soft delete
    Undo    = "W"       # Undo last delete
    Quit    = "Escape"  # Quit
}
# --------------------

$TrashDir = Join-Path $BaseDir ".trash"
New-Item -ItemType Directory -Force -Path $TrashDir  | Out-Null
New-Item -ItemType Directory -Force -Path $ExportDir | Out-Null

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$OutfitColors = @{
    mahousyouzyo = [System.Drawing.Color]::FromArgb(160, 120, 200)
    seihuku      = [System.Drawing.Color]::FromArgb(80,  130, 200)
    mizugi       = [System.Drawing.Color]::FromArgb(60,  180, 200)
    natuhuku     = [System.Drawing.Color]::FromArgb(80,  180, 110)
    huyuhuku     = [System.Drawing.Color]::FromArgb(190, 140, 100)
    nemaki       = [System.Drawing.Color]::FromArgb(190, 180, 90)
}

$outfitOrder = @{}
for ($i = 0; $i -lt $OutfitKeys.Count; $i++) { $outfitOrder[$OutfitKeys[$i]] = $i }

# Load all images
$allList = [System.Collections.Generic.List[PSCustomObject]]::new()
foreach ($outfit in $OutfitKeys) {
    $outfitDir = Join-Path $BaseDir $outfit
    if (-not (Test-Path $outfitDir)) { continue }
    Get-ChildItem -Path $outfitDir -Filter "pose*.png" | Sort-Object Name | ForEach-Object {
        if ($_.Name -match "pose(\d+)_(\d+)\.png") {
            $allList.Add([PSCustomObject]@{
                Path    = $_.FullName
                Outfit  = $outfit
                PoseNum = [int]$Matches[1]
                ImgNum  = [int]$Matches[2]
                Name    = $_.Name
            })
        }
    }
}

$Script:Images = @($allList | Sort-Object { $outfitOrder[$_.Outfit] }, PoseNum, ImgNum)

if ($Script:Images.Count -eq 0) {
    [System.Windows.Forms.MessageBox]::Show("No images found in:`n$BaseDir`n`nCheck that outfit subfolders exist with pose##_##.png files.", "No Images Found")
    exit
}

$Script:Idx         = 0
$Script:DeleteStack = [System.Collections.Stack]::new()
$Script:Approved    = [System.Collections.Generic.HashSet[string]]::new()

function Get-Img { $Script:Images[$Script:Idx] }

function Load-Bmp($path) {
    try {
        $bytes = [System.IO.File]::ReadAllBytes($path)
        $ms    = [System.IO.MemoryStream]::new($bytes)
        return  [System.Drawing.Image]::FromStream($ms)
    } catch { return $null }
}

function Get-OutfitColor($outfit) {
    if ($OutfitColors.ContainsKey($outfit)) { return $OutfitColors[$outfit] }
    return [System.Drawing.Color]::FromArgb(120, 120, 120)
}

function Update-Display {
    if ($Script:Images.Count -eq 0) {
        $Script:lblHeader.Text      = "No images remaining"
        $Script:lblHeader.BackColor = [System.Drawing.Color]::DimGray
        $Script:lblApproved.Visible = $false
        $Script:lblBanner.Visible   = $false
        $Script:lblStatus.Text      = "All done. Press $($KeyConfig.Export) to export approved images."
        $old = $Script:pictureBox.Image
        $Script:pictureBox.Image = $null
        if ($null -ne $old) { $old.Dispose() }
        return
    }

    $img        = Get-Img
    $isApproved = $Script:Approved.Contains($img.Path)

    $Script:lblHeader.Text      = "$($img.Outfit.ToUpper())   Pose $("{0:D2}" -f $img.PoseNum)   [ $($Script:Idx + 1) / $($Script:Images.Count) ]"
    $Script:lblHeader.BackColor = Get-OutfitColor $img.Outfit
    $Script:lblApproved.Visible = $isApproved
    $Script:borderPanel.BackColor = if ($isApproved) {
        [System.Drawing.Color]::FromArgb(40, 210, 40)
    } else {
        [System.Drawing.Color]::FromArgb(40, 40, 40)
    }

    $showBanner = $false
    if ($Script:Idx -gt 0) {
        $prev = $Script:Images[$Script:Idx - 1]
        if ($prev.Outfit -ne $img.Outfit -or $prev.PoseNum -ne $img.PoseNum) {
            $Script:lblBanner.Text      = ">> NEW: $($img.Outfit.ToUpper()) / Pose $("{0:D2}" -f $img.PoseNum) <<"
            $Script:lblBanner.BackColor = [System.Drawing.Color]::FromArgb(200, 60, 60)
            $showBanner = $true
        }
    }
    $Script:lblBanner.Visible = $showBanner

    $bmp = Load-Bmp $img.Path
    $old = $Script:pictureBox.Image
    $Script:pictureBox.Image = $bmp
    if ($null -ne $old) { $old.Dispose() }

    $Script:lblStatus.Text = "Approved: $($Script:Approved.Count)   |   $($KeyConfig.Delete)=Delete   $($KeyConfig.Approve)=Approve   $($KeyConfig.Undo)=Undo   $($KeyConfig.Export)=Export   $($KeyConfig.Quit)=Quit"
}

function Move-Next { if ($Script:Idx -lt $Script:Images.Count - 1) { $Script:Idx++; Update-Display } }
function Move-Prev { if ($Script:Idx -gt 0) { $Script:Idx--; Update-Display } }

function Toggle-Approval {
    if ($Script:Images.Count -eq 0) { return }
    $path = (Get-Img).Path
    if ($Script:Approved.Contains($path)) { $Script:Approved.Remove($path) | Out-Null }
    else { $Script:Approved.Add($path) | Out-Null }
    Update-Display
}

function Delete-Current {
    if ($Script:Images.Count -eq 0) { return }
    $img = Get-Img
    if ($Script:Approved.Contains($img.Path)) {
        $Script:lblBanner.Text      = ">> LOCKED - Unapprove first (press $($KeyConfig.Approve)) <<"
        $Script:lblBanner.BackColor = [System.Drawing.Color]::FromArgb(200, 100, 0)
        $Script:lblBanner.Visible   = $true
        return
    }
    if (-not (Test-Path $img.Path)) {
        $Script:Images = @($Script:Images | Where-Object { $_.Path -ne $img.Path })
        if ($Script:Idx -ge $Script:Images.Count) { $Script:Idx = [Math]::Max(0, $Script:Images.Count - 1) }
        Update-Display; return
    }
    $trashDest = Join-Path (Join-Path $TrashDir $img.Outfit) $img.Name
    New-Item -ItemType Directory -Force -Path (Join-Path $TrashDir $img.Outfit) | Out-Null
    $old = $Script:pictureBox.Image; $Script:pictureBox.Image = $null
    if ($null -ne $old) { $old.Dispose() }
    Move-Item -Path $img.Path -Destination $trashDest -Force
    $Script:DeleteStack.Push(@{ From=$trashDest; To=$img.Path; Outfit=$img.Outfit; PoseNum=$img.PoseNum; ImgNum=$img.ImgNum; Name=$img.Name })
    $Script:Images = @($Script:Images | Where-Object { $_.Path -ne $img.Path })
    if ($Script:Idx -ge $Script:Images.Count) { $Script:Idx = [Math]::Max(0, $Script:Images.Count - 1) }
    Update-Display
}

function Undo-Delete {
    if ($Script:DeleteStack.Count -eq 0) { return }
    $entry = $Script:DeleteStack.Pop()
    if (-not (Test-Path $entry.From)) { return }
    Move-Item -Path $entry.From -Destination $entry.To -Force
    $restored = [PSCustomObject]@{ Path=$entry.To; Outfit=$entry.Outfit; PoseNum=$entry.PoseNum; ImgNum=$entry.ImgNum; Name=$entry.Name }
    $Script:Images = @(($Script:Images + $restored) | Sort-Object { $outfitOrder[$_.Outfit] }, PoseNum, ImgNum)
    $paths = $Script:Images | ForEach-Object { $_.Path }
    $foundIdx = [array]::IndexOf($paths, $entry.To)
    $Script:Idx = if ($foundIdx -ge 0) { $foundIdx } else { 0 }
    Update-Display
}

function Export-Approved {
    if ($Script:Approved.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show("No approved images.", "Export"); return
    }
    $res = [System.Windows.Forms.MessageBox]::Show(
        "Copy $($Script:Approved.Count) approved images to:`n$ExportDir`n`nContinue?",
        "Export Approved", "YesNo", "Question")
    if ($res -ne "Yes") { return }
    $copied = 0
    foreach ($path in $Script:Approved) {
        if (Test-Path $path) {
            $outfit  = Split-Path (Split-Path $path -Parent) -Leaf
            $destDir = Join-Path $ExportDir $outfit
            New-Item -ItemType Directory -Force -Path $destDir | Out-Null
            Copy-Item -Path $path -Destination (Join-Path $destDir (Split-Path $path -Leaf)) -Force
            $copied++
        }
    }
    [System.Windows.Forms.MessageBox]::Show("Exported $copied images to:`n$ExportDir", "Done")
}

# ---- Build Form ----
$form = New-Object System.Windows.Forms.Form
$form.Text          = "LoRA Curation Tool"
$form.Size          = New-Object System.Drawing.Size(1200, 940)
$form.StartPosition = "CenterScreen"
$form.BackColor     = [System.Drawing.Color]::FromArgb(30, 30, 30)
$form.KeyPreview    = $true

$Script:lblHeader = New-Object System.Windows.Forms.Label
$Script:lblHeader.Size      = New-Object System.Drawing.Size(1200, 50)
$Script:lblHeader.Location  = New-Object System.Drawing.Point(0, 0)
$Script:lblHeader.Font      = New-Object System.Drawing.Font("Consolas", 16, [System.Drawing.FontStyle]::Bold)
$Script:lblHeader.TextAlign = "MiddleCenter"
$Script:lblHeader.Anchor    = "Top, Left, Right"
$form.Controls.Add($Script:lblHeader)

$Script:lblBanner = New-Object System.Windows.Forms.Label
$Script:lblBanner.Size      = New-Object System.Drawing.Size(1200, 28)
$Script:lblBanner.Location  = New-Object System.Drawing.Point(0, 50)
$Script:lblBanner.Font      = New-Object System.Drawing.Font("Consolas", 10, [System.Drawing.FontStyle]::Bold)
$Script:lblBanner.TextAlign = "MiddleCenter"
$Script:lblBanner.ForeColor = [System.Drawing.Color]::White
$Script:lblBanner.Visible   = $false
$Script:lblBanner.Anchor    = "Top, Left, Right"
$form.Controls.Add($Script:lblBanner)

$Script:borderPanel = New-Object System.Windows.Forms.Panel
$Script:borderPanel.Location  = New-Object System.Drawing.Point(0, 78)
$Script:borderPanel.Size      = New-Object System.Drawing.Size(1200, 810)
$Script:borderPanel.BackColor = [System.Drawing.Color]::FromArgb(40, 40, 40)
$Script:borderPanel.Anchor    = "Top, Left, Right, Bottom"
$form.Controls.Add($Script:borderPanel)

$Script:pictureBox = New-Object System.Windows.Forms.PictureBox
$Script:pictureBox.Location  = New-Object System.Drawing.Point(6, 6)
$Script:pictureBox.Size      = New-Object System.Drawing.Size(1188, 798)
$Script:pictureBox.SizeMode  = "Zoom"
$Script:pictureBox.BackColor = [System.Drawing.Color]::FromArgb(20, 20, 20)
$Script:pictureBox.Anchor    = "Top, Left, Right, Bottom"
$Script:borderPanel.Controls.Add($Script:pictureBox)

$Script:lblApproved = New-Object System.Windows.Forms.Label
$Script:lblApproved.Text      = "  APPROVED  "
$Script:lblApproved.AutoSize  = $true
$Script:lblApproved.Location  = New-Object System.Drawing.Point(16, 16)
$Script:lblApproved.Font      = New-Object System.Drawing.Font("Consolas", 14, [System.Drawing.FontStyle]::Bold)
$Script:lblApproved.BackColor = [System.Drawing.Color]::FromArgb(40, 210, 40)
$Script:lblApproved.ForeColor = [System.Drawing.Color]::Black
$Script:lblApproved.Visible   = $false
$Script:lblApproved.Anchor    = "Top, Left"
$Script:borderPanel.Controls.Add($Script:lblApproved)
$Script:borderPanel.Controls.SetChildIndex($Script:lblApproved, 0)

$Script:lblStatus = New-Object System.Windows.Forms.Label
$Script:lblStatus.Size      = New-Object System.Drawing.Size(1200, 24)
$Script:lblStatus.Location  = New-Object System.Drawing.Point(0, 888)
$Script:lblStatus.Font      = New-Object System.Drawing.Font("Consolas", 9)
$Script:lblStatus.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 50)
$Script:lblStatus.ForeColor = [System.Drawing.Color]::LightGray
$Script:lblStatus.TextAlign = "MiddleCenter"
$Script:lblStatus.Anchor    = "Bottom, Left, Right"
$form.Controls.Add($Script:lblStatus)

$form.Add_KeyDown({
    param($s, $e)
    $key = $e.KeyCode.ToString()
    if ($e.Control) {
        if ($key -eq $KeyConfig.Undo)   { Undo-Delete;     $e.Handled = $true }
        if ($key -eq $KeyConfig.Export) { Export-Approved; $e.Handled = $true }
        return
    }
    if ($key -in @("Right","Down") -or $key -eq $KeyConfig.Next) { Move-Next;       $e.Handled = $true; return }
    if ($key -in @("Left","Up")    -or $key -eq $KeyConfig.Prev) { Move-Prev;       $e.Handled = $true; return }
    if ($key -eq $KeyConfig.Delete)  { Delete-Current;  $e.Handled = $true; return }
    if ($key -eq $KeyConfig.Approve) { Toggle-Approval; $e.Handled = $true; return }
    if ($key -eq $KeyConfig.Export)  { Export-Approved; $e.Handled = $true; return }
    if ($key -eq $KeyConfig.Undo)    { Undo-Delete;     $e.Handled = $true; return }
    if ($key -eq $KeyConfig.Quit)    { $form.Close();   $e.Handled = $true; return }
})

Update-Display
$form.ShowDialog() | Out-Null
if ($null -ne $Script:pictureBox.Image) { $Script:pictureBox.Image.Dispose() }
