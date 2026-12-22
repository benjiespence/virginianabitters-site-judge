# Builds snapshot.json: the visible text and links of each page of the virginiana Bitters site,
# for the Site Judge to score. Run it again after the site changes, then republish snapshot.json.
param(
  [string]$Site = "C:\Users\acons\virginiana-bitters-site",
  [string]$Out = (Join-Path $PSScriptRoot "snapshot.json")
)

$pages = [ordered]@{
  'index.html' = 'Home'; 'how-to-use.html' = 'How to Use'; 'pairings.html' = 'Pairings';
  'recipes.html' = 'Recipes'; 'stock.html' = 'In Stock'; 'markets.html' = 'Markets'; 'faq.html' = 'FAQ'; 'contact.html' = 'Contact'
}

function Get-Text([string]$html) {
  $h = $html
  $h = [regex]::Replace($h, '(?s)<!--.*?-->', '')
  $h = [regex]::Replace($h, '(?s)<(script|style)[^>]*>.*?</\1>', '')
  $h = [regex]::Replace($h, '(?s)<button[^>]*>.*?</button>', '')
  # Keep links visible to the judge as [link text](target)
  $h = [regex]::Replace($h, '(?s)<a [^>]*href="([^"]+)"[^>]*>(.*?)</a>', '[$2]($1)')
  $h = [regex]::Replace($h, '(?i)<h[1-3][^>]*>', "`n`n## ")
  $h = [regex]::Replace($h, '(?i)</h[1-3]>', "`n")
  $h = [regex]::Replace($h, '(?i)<li[^>]*>', "`n- ")
  $h = [regex]::Replace($h, '(?i)<dt[^>]*>', "`n")
  $h = [regex]::Replace($h, '(?i)</dt>', ': ')
  $h = [regex]::Replace($h, '(?i)<(p|div|section|article|ul|ol|dl|br)[^>]*>', "`n")
  $h = [regex]::Replace($h, '<[^>]+>', '')
  $h = [System.Net.WebUtility]::HtmlDecode($h)
  $h = [regex]::Replace($h, '[ \t]+', ' ')
  $h = [regex]::Replace($h, ' *\n *', "`n")
  $h = [regex]::Replace($h, '\n{3,}', "`n`n")
  return $h.Trim()
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
$result = @()

# The Inventory sheet drives the stock list, the "other flavors" sentence, and the Pairings bespoke tags.
$csv = $null
try {
  $csv = (Invoke-WebRequest "https://docs.google.com/spreadsheets/d/1gwZtf2W5FsF-CHQZiF0qJPjppsDoci4cfTQnlKMUqgY/gviz/tq?tqx=out:csv&sheet=Inventory" -UseBasicParsing).Content | ConvertFrom-Csv
} catch { }
function Test-Yes($v) { return [string]$v -match '^(y|yes|true|x)\b' }
function Get-Total($r) { $t = 0; [void][int]::TryParse([string]$r.'Total in stock', [ref]$t); return $t }
# Same rule as the site: bitters and regular extracts always show; bespoke extracts only while in stock or made to order.
function Test-Shown($r) { return ($r.Type -like "Bitters*") -or -not (Test-Yes $r.Bespoke) -or (Get-Total $r) -gt 0 -or (Test-Yes $r.'Made to order') }
function Join-List($items) {
  $a = @($items)
  if ($a.Count -le 1) { return ($a -join '') }
  if ($a.Count -eq 2) { return "$($a[0]) and $($a[1])" }
  return (($a[0..($a.Count - 2)] -join ', ') + ", and " + $a[-1])
}
function Get-Key([string]$s) { return ($s.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '' -replace [char]0x2019, "'").ToLower().Trim() }
foreach ($file in $pages.Keys) {
  $html = [IO.File]::ReadAllText((Join-Path $Site $file), $utf8)
  $title = $pages[$file]
  $h1 = [regex]::Match($html, '(?s)<h1[^>]*>(.*?)</h1>').Groups[1].Value
  $main = [regex]::Match($html, '(?s)<main[^>]*>(.*?)</main>').Groups[1].Value
  $main = [regex]::Replace($main, '(?s)<section class="hero[^"]*">.*?</section>', '')

  # Filter buttons are stripped as page text, so list them on one line the judge can read.
  $main = [regex]::Replace($main, '(?s)<div class="pair-filter"[^>]*>\s*<span>(.*?)</span>(.*?)</div>', {
    param($m)
    $btns = [regex]::Matches($m.Groups[2].Value, '(?s)<button[^>]*>(.*?)</button>') | ForEach-Object { [System.Net.WebUtility]::HtmlDecode($_.Groups[1].Value) }
    "<p>Filter buttons (they work on the live site): " + $m.Groups[1].Value + " " + ($btns -join ' | ') + "</p>"
  })

  if ($file -eq 'index.html') {
    # Scroll arrows between Home sections: show them as one readable line, not as page text.
    $main = [regex]::Replace($main, '(?s)<a class="scroll-cue[^"]*"[^>]*>.*?<span class="scroll-cue-text">(.*?)</span>.*?</a>', '')
    if ($csv) {
      # Both extract lists load live from the Inventory sheet.
      $names0 = @{ "Mala Citrus" = "M$([char]0xE1)l$([char]0xE0) Citrus" }
      $ex = @($csv | Where-Object { $_.Type -notlike "Bitters*" })
      $reg = @($ex | Where-Object { -not (Test-Yes $_.Bespoke) } | ForEach-Object { if ($names0.ContainsKey($_.Product)) { $names0[$_.Product] } else { $_.Product } })
      $bes = @($ex | Where-Object { (Test-Yes $_.Bespoke) -and (Test-Shown $_) } | ForEach-Object { $_.Product })
      if ($reg.Count) { $main = [regex]::Replace($main, '(?s)(<ul class="pill-list" id="extract-list">).*?(</ul>)', { param($m) $m.Groups[1].Value + (($reg | ForEach-Object { "<li>$_</li>" }) -join '') + $m.Groups[2].Value }) }
      if ($bes.Count) { $main = $main -replace '<ul class="pill-list" id="bespoke-list"></ul>', ('<ul class="pill-list">' + (($bes | ForEach-Object { "<li>$_</li>" }) -join '') + '</ul>') }
      else { $main = [regex]::Replace($main, '(?s)<div id="bespoke-now" hidden>.*?</div>', '') }
    }
  }
  if ($file -eq 'pairings.html' -and $csv) {
    # Bespoke tags load live: "Bespoke: available now" or "Bespoke: sold out for now".
    $main = [regex]::Replace($main, '(<h3>([^<]*)</h3>\s*<p class="bespoke-tag">)Bespoke(</p>)', {
      param($m)
      $k = Get-Key ([System.Net.WebUtility]::HtmlDecode($m.Groups[2].Value))
      $row = $csv | Where-Object { $n = Get-Key $_.Product; $n.StartsWith($k) -or $k.StartsWith($n) } | Select-Object -First 1
      $status = if (-not $row) { 'Bespoke' } elseif (Test-Shown $row) { 'Bespoke: available now' } else { 'Bespoke: sold out for now' }
      $m.Groups[1].Value + $status + $m.Groups[3].Value
    })
  }
  if ($file -eq 'recipes.html') {
    # The product filter buttons are built by JavaScript from the bold product names in each recipe.
    $prods = [regex]::Matches($main, '<strong>(.*?)</strong>') | ForEach-Object { [System.Net.WebUtility]::HtmlDecode($_.Groups[1].Value) -replace '\s+(Bitters|Extract)$', '' } | Select-Object -Unique
    $bit = @($prods | Where-Object { $_.StartsWith('#') } | Sort-Object)
    $ext = @($prods | Where-Object { -not $_.StartsWith('#') } | Sort-Object)
    $main = $main -replace '<div class="pair-filter recipe-filter"[^>]*></div>', ("<p>Filter buttons (they work on the live site): Show recipes with: Everything | " + (($bit + $ext) -join ' | ') + "</p>")
  }
  $intro = ''
  if ($file -eq 'index.html') {
    $lede = [regex]::Match($html, '(?s)<p class="lede">(.*?)</p>').Groups[1].Value
    $intro = "Slogan: Explore a new world of flavor. (An arrivals-board animation flips the first word: Discover, then one random word each from a find-it, make-it, and enjoy-it group, settling on Explore.)`nTagline: $lede`nButtons: See what's in stock / Get the recipes`n(A floating scroll arrow at the bottom of the screen points to the next section: Meet the bitters, then Explore the extracts, then Where to find me.)`n`n"
  } else {
    # Subpages now carry their h1 inside <main>, so only add it here if it isn't already there.
    $intro = if ($main -match '<h1') { '' } else { "## " + (Get-Text $h1) + "`n`n" }
  }
  $names = @{ "#3 House" = "#3 House Aromatic"; "Mala Citrus" = "M$([char]0xE1)l$([char]0xE0) Citrus" }  # same display names as the site
  if ($file -eq 'stock.html' -and $csv) {
    # "Other flavors I've made before" sentence: bespoke extracts that are sold out and not made to order.
    $past = @($csv | Where-Object { $_.Type -notlike "Bitters*" -and -not (Test-Shown $_) } | ForEach-Object { $_.Product } | Sort-Object)
    if ($past.Count) { $main = $main -replace '<p id="past-extracts" hidden></p>', ("<p>Other flavors I've made before include " + (Join-List $past) + ".</p>") }
  }
  $text = $intro + (Get-Text $main)

  if ($file -eq 'stock.html') {
    # The stock list loads live from the Inventory sheet, so add what it shows right now.
    try {
      if (-not $csv) { throw "no sheet" }
      $shown = $csv | Where-Object { Test-Shown $_ }
      function Get-Card($r) {
        $n = if ($names.ContainsKey($r.Product)) { $names[$r.Product] } else { $r.Product }
        $t = Get-Total $r
        $avail = if ($r.Availability) { $r.Availability.Trim().Substring(0,1).ToLower() + $r.Availability.Trim().Substring(1) } else { "" }
        $made = Test-Yes $r.'Made to order'
        $badge = if ($made) { "More on hand" } elseif ($t -eq 0 -and $avail) { "Sold out, back in $avail" } elseif ($t -eq 0) { "Sold out" } elseif ($t -le 2) { "Only $t left" } else { "In stock" }
        # Read like the card on the site: name, bespoke tag, bottle counts by size, status badge, then any restock note.
        $note = if ($avail -and $t -gt 0 -and -not $made) { " Note under the badge: More coming in $avail." } else { "" }
        $tag = ""  # extracts are grouped under Regular and Bespoke subheadings, so cards carry no tag
        $sizes = if ($r.Type -like "Bitters*") { "2 oz.: $($r.'2 oz. in stock'), 4 oz.: $($r.'4 oz. in stock')" } else { "2 oz.: $($r.'2 oz. in stock')" }
        if ($made -and $t -eq 0) { $sizes = "Bottled on request" }  # same as the site: made to order with none bottled
        "- ${n}${tag}. $sizes. Badge: $badge.$note"
      }
      $bitters = ($shown | Where-Object { $_.Type -like "Bitters*" } | ForEach-Object { Get-Card $_ }) -join "`n"
      $exAll = @($shown | Where-Object { $_.Type -notlike "Bitters*" })
      $exReg = ($exAll | Where-Object { -not (Test-Yes $_.Bespoke) } | ForEach-Object { Get-Card $_ }) -join "`n"
      $exBes = ($exAll | Where-Object { Test-Yes $_.Bespoke } | ForEach-Object { Get-Card $_ }) -join "`n"
      $extracts = if ($exReg -and $exBes) { "### Regular Extracts`n$exReg`n`n### Bespoke Extracts`n$exBes" } else { "$exReg$exBes" }
      $text = $text -replace "Checking current stock[^\n]*", "Last checked $(Get-Date -Format 'MMM d, yyyy, h:mm tt')."
      # Put the cards under their headings, as visitors see them (they load live from the inventory sheet).
      $text = $text -replace "## Bitters\s*", "## Bitters`n$bitters`n`n" -replace "## Extracts\s*", "## Extracts`n$extracts`n`n"
    } catch { $text += "`n`n(Live stock list could not be loaded for this snapshot.)" }
  }

  $links = [regex]::Matches($main, 'href="([^"]+)"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
  $result += [ordered]@{ file = $file; name = $title; text = $text; links = @($links) }
}

$snapshot = [ordered]@{ site = "www.virginianabitters.com"; taken = (Get-Date -Format "yyyy-MM-dd HH:mm"); pages = $result }
[IO.File]::WriteAllText($Out, ($snapshot | ConvertTo-Json -Depth 5), $utf8)
"Wrote $Out ($((Get-Item $Out).Length) bytes, $($result.Count) pages)"
