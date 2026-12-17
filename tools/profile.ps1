# ゲームを関数の時間の記録つきで起動して、終わったら要約(perf\summary_日時.txt)を作る。
# 使い方:  powershell -ExecutionPolicy Bypass -File tools\profile.ps1
#   重い場面まで遊んで、ゲームのウィンドウを閉じると要約ができる。
#   -Log ファイル  … 起動せずに、前の記録を要約し直す
param(
	[string]$Godot = "$env:USERPROFILE\Godot\Godot_v4.8-stable_mono_win64\Godot_v4.8-stable_mono_win64_console.exe",
	[string]$Log = "",
	[string]$Note = "",
	[string[]]$GodotArgs = @()
)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$out = Join-Path $root "perf"
New-Item -ItemType Directory -Force $out | Out-Null
if (-not (Test-Path "$out\.gdignore")) { New-Item -ItemType File "$out\.gdignore" | Out-Null }
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"

if (-not $Log) {
	$Log = "$out\raw_$stamp.log"
	Write-Host "記録中です。重い場面まで遊んで、ゲームのウィンドウを閉じてください。"
	Write-Host "(画面が固まったままになったら、エラーで止まっています。ここで c と Enter)"
	$arguments = @("-d", "--profiling", "--path", "`"$root`"") + $GodotArgs
	Start-Process -FilePath $Godot -ArgumentList $arguments -NoNewWindow -Wait -RedirectStandardOutput $Log -RedirectStandardError "$out\errors_$stamp.log"
}

# 記録を読む: "FRAME: total: x script: y/.." のあとに、関数ごとの2行が続く
$frames = New-Object System.Collections.Generic.List[object]
$frame = $null
$name = $null
foreach ($line in [System.IO.File]::ReadLines((Resolve-Path $Log).Path, [System.Text.Encoding]::UTF8)) {
	if ($line -match '^FRAME: total: ([\d.]+) script: ([\d.]+)') {
		$frame = [pscustomobject]@{ Total = [double]$Matches[1]; Script = [double]$Matches[2]; Funcs = New-Object System.Collections.Generic.List[object] }
		$frames.Add($frame)
		$name = $null
	}
	elseif ($line -match '^ACCUMULATED') { $frame = $null }
	elseif ($frame -and $line -match '^\d+:(.+)$') { $name = $Matches[1] }
	elseif ($frame -and $name -and $line -match 'total: ([\d.]+)/.*self: ([\d.]+)/.*tcalls: (\d+)') {
		# _pace_frame は、60fps に合わせて次のフレームまで待っているだけの時間。重さではないので引く
		if ($name -like '*::_pace_frame') { $frame.Script = [math]::Max($frame.Script - [double]$Matches[2], 0) }
		else { $frame.Funcs.Add(@($name, [double]$Matches[1], [double]$Matches[2], [int]$Matches[3])) }
		$name = $null
	}
}
if ($frames.Count -eq 0) { Write-Host "記録がありません: $Log"; exit 1 }

# 遊んでいる場面だけを数える(メニューと、読み込みで一瞬止まったフレームは除く)
$play = @($frames | Where-Object {
	$_.Script -lt 0.2 -and ($_.Funcs | Where-Object { $_[0] -match '^res://(Player\.gd|enemy_bullet\.gd|GameScene/Player/)' })
})
$skipped = $frames.Count - $play.Count
if ($play.Count -eq 0) { Write-Host "遊んでいる場面の記録がありません: $Log"; exit 1 }
$sorted = @($play | Sort-Object Script)
function Get-Ms($p) { "{0,7:N2} ms" -f ($sorted[[int][math]::Floor(($sorted.Count - 1) * $p)].Script * 1000) }

function Get-Table($list) {
	$sum = @{}
	foreach ($f in $list) {
		foreach ($x in $f.Funcs) {
			if (-not $sum.ContainsKey($x[0])) { $sum[$x[0]] = @(0.0, 0.0, 0, 0) }
			$s = $sum[$x[0]]
			$s[0] += $x[2]; $s[1] += $x[1]; $s[2] += $x[3]; $s[3] = [math]::Max($s[3], $x[3])
		}
	}
	$rows = @("| 自分の時間 ms/フレーム | 呼んだ先も含む ms | 呼び出し/フレーム(最大) | 関数 |", "|---|---|---|---|")
	foreach ($e in ($sum.GetEnumerator() | Sort-Object { $_.Value[0] } -Descending | Select-Object -First 15)) {
		$rows += "| {0:N3} | {1:N3} | {2:N0} ({3}) | {4} |" -f ($e.Value[0] * 1000 / $list.Count), ($e.Value[1] * 1000 / $list.Count), ($e.Value[2] / $list.Count), $e.Value[3], $e.Key
	}
	$rows
}

$slowCount = [math]::Max([int]($sorted.Count * 0.05), 1)
$slow = @($sorted | Select-Object -Last $slowCount)
$text = @(
	"# 記録の要約 $stamp",
	"メモ: $Note",
	"ブランチ: $(git -C $root branch --show-current) / $(git -C $root log -1 --format=%h)",
	"サンプル数: $($play.Count) 個(Godot は約1秒に1回、1フレームぶんを出す。ほかに $skipped 個は読み込みやメニューなので除いた)",
	"",
	"## 1フレームのスクリプトの時間(60fps の予算は 16.7 ms)",
	"中央値 $(Get-Ms 0.5) / 95% $(Get-Ms 0.95) / 99% $(Get-Ms 0.99) / 最大 $(Get-Ms 1.0)",
	"",
	"## 遅いほうから 5% のサンプル($slowCount 個)で重い関数"
) + (Get-Table $slow) + @("", "## 全体で重い関数") + (Get-Table $play) + @(
	"",
	"注意: GDScript の時間だけで、描画や物理エンジンの時間は入らない。フレームごとの上位の関数しか出ないので、軽い関数は少なく数えられる。記録中は、記録そのもののぶん遅くなる。抜き取りなので、重い場面に 1〜2 分いると数字が安定する。"
)
$summary = "$out\summary_$stamp.txt"
[System.IO.File]::WriteAllLines($summary, [string[]]$text, (New-Object System.Text.UTF8Encoding $true))
Write-Host "要約: $summary"
