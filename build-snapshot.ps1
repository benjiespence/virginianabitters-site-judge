# Builds snapshot.json: the visible text and links of each page of the virginiana Bitters site,
# for the Site Judge to score. Run it again after the site changes, then republish snapshot.json.
param(
  [string]$Site = "C:\Users\acons\virginiana-bitters-site",
  [string]$Out = (Join-Path $PSScriptRoot "snapshot.json")
)

$pages = [ordered]@{
  'index.html' = 'Home'; 'how-to-use.html' = 'How to Use'; 'pairings.html' = 'Pairings';
  'recipes.html' = 'Recipes'; 'stock.html' = 'In Stock'; 'markets.html' = 'Markets'; 'faq.html' = 'FAQ'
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
foreach ($file in $pages.Keys) {
  $html = [IO.File]::ReadAllText((Join-Path $Site $file), $utf8)
  $title = $pages[$file]
  $h1 = [regex]::Match($html, '(?s)<h1[^>]*>(.*?)</h1>').Groups[1].Value
  $main = [regex]::Match($html, '(?s)<main[^>]*>(.*?)</main>').Groups[1].Value
  $main = [regex]::Replace($main, '(?s)<section class="hero[^"]*">.*?</section>', '')
  $intro = ''
  if ($file -eq 'index.html') {
    $lede = [regex]::Match($html, '(?s)<p class="lede">(.*?)</p>').Groups[1].Value
    $intro = "Slogan: Explore a new world of flavor.`nTagline: $lede`nButtons: See what's in stock / Get the recipes`n`n"
  } else {
    $intro = "## " + (Get-Text $h1) + "`n`n"
  }
  $text = $intro + (Get-Text $main)

  if ($file -eq 'stock.html') {
    # The stock list loads live from the Inventory sheet, so add what it shows right now.
    try {
      $csv = (Invoke-WebRequest "https://docs.google.com/spreadsheets/d/1gwZtf2W5FsF-CHQZiF0qJPjppsDoci4cfTQnlKMUqgY/gviz/tq?tqx=out:csv&sheet=Inventory" -UseBasicParsing).Content | ConvertFrom-Csv
      $names = @{ "#3 House" = "#3 House Aromatic"; "Mala Citrus" = "M$([char]0xE1)l$([char]0xE0) Citrus" }  # same display names as the site
      # Same rules as the site: bitters and core extracts always show; other extracts only while in stock.
      $core = @("Cassia Cinnamon","Cranberry","Gentian Root","Graham Cracker","Green Cardamom","Lavender","Lemon Verbena","Mala Citrus","Passion Fruit","Pink Peppercorn","Schizandra","Vanilla")
      $shown = $csv | Where-Object { $prod = $_.Product; $_.Type -like "Bitters*" -or [int]$_.'Total in stock' -gt 0 -or $_.'Made to order' -match '^(y|yes|true|x)\b' -or @($core | Where-Object { $prod.StartsWith($_) }).Count -gt 0 }
      function Get-Card($r) {
        $n = if ($names.ContainsKey($r.Product)) { $names[$r.Product] } else { $r.Product }
        $t = [int]$r.'Total in stock'
        $avail = if ($r.Availability) { $r.Availability.Trim().Substring(0,1).ToLower() + $r.Availability.Trim().Substring(1) } else { "" }
        $made = $r.'Made to order' -match '^(y|yes|true|x)\b'
        $badge = if ($made) { "Made to order (I can make more bottles anytime.)" } elseif ($t -eq 0 -and $avail) { "Back in $avail" } elseif ($t -eq 0) { "Sold out" } elseif ($t -le 2) { "Only $t left" } else { "In stock" }
        if ($avail -and $t -gt 0 -and -not $made) { $badge += " (More coming in $avail.)" }
        "- ${n}: $badge"
      }
      $bitters = ($shown | Where-Object { $_.Type -like "Bitters*" } | ForEach-Object { Get-Card $_ }) -join "`n"
      $extracts = ($shown | Where-Object { $_.Type -notlike "Bitters*" } | ForEach-Object { Get-Card $_ }) -join "`n"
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
