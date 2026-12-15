# NetDeploy -> hoofdmodule
# Laadt alle functies uit Private/ en Public/.

$private = @(Get-ChildItem -Path "$PSScriptRoot/Private" -Filter '*.ps1' -ErrorAction SilentlyContinue)
$public  = @(Get-ChildItem -Path "$PSScriptRoot/Public"  -Filter '*.ps1' -ErrorAction SilentlyContinue)

foreach ($file in @($private + $public)) {
    try {
        . $file.FullName
    }
    catch {
        throw "NetDeploy: kon '$($file.Name)' niet laden: $_"
    }
}

Export-ModuleMember -Function $public.BaseName