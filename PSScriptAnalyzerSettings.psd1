@{
    # PSScriptAnalyzer config for Looker.
    # Doc: https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/using-scriptanalyzer

    Severity = @('Error', 'Warning')

    ExcludeRules = @(
        # Write-Host is intentional in user-facing installers: we want colored,
        # ordered, non-pipeline progress output. Write-Information loses colors;
        # Write-Output would pollute the pipeline with strings.
        'PSAvoidUsingWriteHost'
    )

    # Treat other rules as warnings (default behavior).
}
