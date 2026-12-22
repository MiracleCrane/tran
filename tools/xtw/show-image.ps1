param([Parameter(Mandatory=$true)][string]$Path)
# 极简原图查看器：无边框置顶窗口
#   滚轮 = 缩放（以鼠标位置为中心）  左键拖动 = 平移
#   双击 = 适应窗口/原始大小           右键/Esc = 关闭
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$src = New-Object System.Windows.Media.Imaging.BitmapImage
$src.BeginInit()
$src.UriSource = [Uri]$Path
$src.EndInit()

$wa = [System.Windows.SystemParameters]::WorkArea
$maxW = $wa.Width * 0.6
$maxH = $wa.Height * 0.75
$fit = [Math]::Min(1.0, [Math]::Min($maxW / $src.PixelWidth, $maxH / $src.PixelHeight))

$script:scale = New-Object System.Windows.Media.ScaleTransform($fit, $fit)
$script:trans = New-Object System.Windows.Media.TranslateTransform(0, 0)
$group = New-Object System.Windows.Media.TransformGroup
$group.Children.Add($script:scale)
$group.Children.Add($script:trans)

$img = New-Object System.Windows.Controls.Image
$img.Source = $src
$img.Width = $src.PixelWidth
$img.Height = $src.PixelHeight
$img.RenderTransform = $group
$img.RenderTransformOrigin = '0,0'

$canvas = New-Object System.Windows.Controls.Canvas
$canvas.ClipToBounds = $true
$canvas.Children.Add($img)

$win = New-Object System.Windows.Window
$win.WindowStyle = 'None'
$win.AllowsTransparency = $true
$win.Background = 'Transparent'
$win.Topmost = $true
$grid = New-Object System.Windows.Controls.Grid
$grid.Children.Add($canvas)

$hint = New-Object System.Windows.Controls.TextBlock
$hint.Text = '滚轮缩放 · 左键拖动 · 双击切换尺寸 · 0 适应 · 1 原始 · 右键/Esc 关闭'
$hint.Foreground = [System.Windows.Media.Brushes]::White
$hint.FontSize = 12

$hintBox = New-Object System.Windows.Controls.Border
$hintBox.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromArgb(190, 17, 24, 39))
$hintBox.CornerRadius = '5'
$hintBox.Padding = '8,4'
$hintBox.HorizontalAlignment = 'Center'
$hintBox.VerticalAlignment = 'Bottom'
$hintBox.Margin = '8'
$hintBox.Child = $hint
$grid.Children.Add($hintBox)

$win.Content = $grid
$win.Width = $src.PixelWidth * $fit
$win.Height = $src.PixelHeight * $fit
$win.WindowStartupLocation = 'CenterScreen'

# 滚轮缩放（以鼠标位置为锚点）
$win.Add_MouseWheel({
    $factor = if ($_.Delta -gt 0) { 1.15 } else { 1 / 1.15 }
    $newScale = $script:scale.ScaleX * $factor
    if ($newScale -lt 0.05 -or $newScale -gt 20) { return }
    $pos = $_.GetPosition($win)
    # 保持鼠标下的图点不动：T' = M - S'*(M - T)/S
    $script:trans.X = $pos.X - $newScale * ($pos.X - $script:trans.X) / $script:scale.ScaleX
    $script:trans.Y = $pos.Y - $newScale * ($pos.Y - $script:trans.Y) / $script:scale.ScaleY
    $script:scale.ScaleX = $newScale
    $script:scale.ScaleY = $newScale
})

# 左键拖动平移；双击在适应窗口和原始大小之间切换
$script:dragging = $false
$script:dragStart = $null
$script:transStart = $null
$script:moved = 0

$win.Add_MouseLeftButtonDown({
    if ($_.ClickCount -eq 2) {
        $target = if ([Math]::Abs($script:scale.ScaleX - $fit) -lt 0.01) { 1.0 } else { $fit }
        $script:scale.ScaleX = $target; $script:scale.ScaleY = $target
        $script:trans.X = 0; $script:trans.Y = 0
        return
    }
    $script:dragging = $true
    $script:moved = 0
    $script:dragStart = $_.GetPosition($win)
    $script:transStart = @{ X = $script:trans.X; Y = $script:trans.Y }
    [void]$win.CaptureMouse()
})
$win.Add_MouseMove({
    if (-not $script:dragging) { return }
    $pos = $_.GetPosition($win)
    $dx = $pos.X - $script:dragStart.X
    $dy = $pos.Y - $script:dragStart.Y
    $script:moved = [Math]::Max($script:moved, [Math]::Abs($dx) + [Math]::Abs($dy))
    $script:trans.X = $script:transStart.X + $dx
    $script:trans.Y = $script:transStart.Y + $dy
})
$win.Add_MouseLeftButtonUp({
    $script:dragging = $false
    $win.ReleaseMouseCapture()
})
$win.Add_MouseRightButtonUp({ $win.Close() })
$win.Add_KeyDown({
    if ($_.Key -eq 'Escape') { $win.Close(); return }
    if ($_.Key -eq 'D0' -or $_.Key -eq 'NumPad0') {
        $script:scale.ScaleX = $fit; $script:scale.ScaleY = $fit
        $script:trans.X = 0; $script:trans.Y = 0
        return
    }
    if ($_.Key -eq 'D1' -or $_.Key -eq 'NumPad1') {
        $script:scale.ScaleX = 1.0; $script:scale.ScaleY = 1.0
        $script:trans.X = 0; $script:trans.Y = 0
    }
})
[void]$win.ShowDialog()
