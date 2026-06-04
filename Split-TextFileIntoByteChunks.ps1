param (
    [string]$inputFile,
    [string]$outputFolder,
    [switch]$keepOutputOnError,
    $maxChunkSize = 9.5MB
)

if (-not $inputFile) {
    $inputFile = read-host "Enter the path to the input file (e.g., C:\path\to\your_large_file.txt)"
}

if(-not (Test-Path -Path $inputFile -PathType Leaf)) {
    Write-Host "input file `"$inputFile`" is not a valid file. Please input a valid input file."
    exit 1
}

if (-not $outputFolder) {
    $baseDir = Split-Path -Path $inputFile
    $fileNameWithoutExt = [System.IO.Path]::GetFileNameWithoutExtension($inputFile)
    $outputFolder = Join-Path -Path $baseDir -ChildPath $fileNameWithoutExt
    Write-Host "Will output to a new folder in the input file's folder ($outputFolder)"
}

Write-Host "Chunk size is $maxChunkSize bytes"
# $maxChunkSize = 9.5MB  # Kept slightly under 10MB for safety margin

# Target text encoding (defaults to UTF8, choose Unicode or ASCII if required)
$encoding = [System.Text.Encoding]::UTF8

#read for the file being split
$reader = [System.IO.File]::OpenText($inputFile)

$fileIndex = 1
$currentSize = 0
$writer = $null

if (-not (Test-Path $outputFolder)) { New-Item -ItemType Directory -Path $outputFolder | Out-Null }

function Start-NewChunkWriter {
    if ($null -ne $script:writer) { $script:writer.Close() }

    $script:outputPath = Join-Path $outputFolder "split_part_$fileIndex.txt"
    $script:fileIndex++ #update index for next file

    $script:writer = [System.IO.StreamWriter]::new($outputPath, $false, $encoding)
    Write-Host "new writer created for file $outputPath"
    $script:currentSize = 0 #reset size counter
}

try {
    #init first writer
    Start-NewChunkWriter
    $linuNum=1
    while ($null -ne ($line = $reader.ReadLine())) {
        # Calculate size of the line plus newline character in bytes
        $lineByteCount = $encoding.GetByteCount($line + [Environment]::NewLine)

        # If adding this line exceeds the limit, close current file to open a new one
        $queryByteSize = ($currentSize + $lineByteCount)
        if ($queryByteSize -gt $maxChunkSize) {
            Write-Host "Chunk size ($queryByteSize bytes) would exceed max size ($maxChunkSize bytes) if line $linuNum ($lineByteCount bytes) was added. Creating new chunk..."
            #new file writer
            Start-NewChunkWriter

            Write-Host "Created chunk #$fileIndex."
        }

        # Write data and track current file size
        if($null -ne $writer) {
            $writer.WriteLine($line)
        } else {
            Write-Host "Writer was null, not sure why"
        }
        $currentSize += $lineByteCount
        $linuNum++
    }
} catch {
    if (-not $keepOutputOnError -and (Test-Path $outputFolder)) {
        Write-Error "Failed to write chunks, deleting potentially corrupted output..."
        Remove-Item -Path $outputPath -Recurse
    }

} finally {
    if ($null -ne $writer) { $writer.Close() }
    $reader.Close()
}

Write-Host "Done! Split into $($fileIndex - 1) files under $maxChunkSize bytes." -ForegroundColor Green
