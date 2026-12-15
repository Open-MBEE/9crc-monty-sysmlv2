# Idea

This is meant to collaborate on best practices how to build SysML V2 models in a standardizes fashion to enable model interchange going forward.

# 9C RC Monty Sysmlv2 Example Models!

This repository contains SysML v2 example models of selected subsystems of the 9C RC Monty, a 4WS MOA radio-controlled rock crawler, rather than a complete model of the vehicle. So they are from a real development effort on a real product and not just syntetic.

https://9crc.com/


![9C_02](/images/9C_02.png)

## Validating the models

The models are checked with [sysml-toolkit](https://github.com/Open-MBEE/sysml-toolkit) (`sysmlv2`) against the [SysML v2 standard library](https://github.com/Systems-Modeling/SysML-v2-Release) (release `2026-08`). CI validates the model, evaluates computed values, and verifies its requirement satisfaction claims with `sysmlv2 verify`.

The CI workflow also checks them with [OpenSysML](https://github.com/Open-MBEE/OpenSysML), using the standard library bundled with the pinned OpenSysML release: it validates the model (`sysml -validate`), evaluates the computed values listed in `OPENSYSML_EXPRESSIONS` (`sysml -e`) and evaluates the requirements listed in `OPENSYSML_REQUIREMENTS` (`sysml -requirement`).


### Locally (Windows / PowerShell)

```powershell
.\validate.ps1                 # validate all .sysml files (sysmlv2 check)
.\validate.ps1 eval --all      # pass any other sysmlv2 command through
.\validate.ps1 verify          # verify constraints and requirement satisfaction claims
.\validate.ps1 -Update         # re-download the latest sysml-toolkit, then validate
```

On the first run the script downloads the latest Windows release of sysml-toolkit (it verifies the SHA256 checksum) and the SysML v2 standard library into `.bin\`. Later runs reuse them. `.bin\` is git-ignored. Downloading the library requires `git`.

If you change the standard library version, update it in both `validate.ps1` (`$SysmlReleaseVersion`) and the workflow (`SYSML_RELEASE_VERSION`).

### Pull request reports

PR validation updates a single bot comment with the toolkit version and the status of validation, evaluation, and requirement verification. Warnings are included even when the checks pass; full output is available in the validation run's artifacts. The same comment then reports OpenSysML: its version and either a success message or its validation findings, the values that did not evaluate and the requirement results. This also supports fork PRs, subject to the repository's workflow-approval settings.

CI checks, evaluates, and verifies the models; it does not export model JSON.

Validation runs on pull requests, pushes to `main`, and manual dispatches. Feature-branch pushes do not trigger a second validation run.

The read-only validation workflow uploads reporting data. A separate `workflow_run` workflow on the default branch verifies the PR and publishes the comment using `actions: read` and `pull-requests: write` permissions. The reporting workflow must already be on the default branch before GitHub will trigger it.

To test before merging, open a PR in this repository and wait for its **SysML v2 Validation** run. Check its summary and its `sysml-pr-comment-data-<attempt>` and `opensysml-pr-comment-data-<attempt>` artifacts, then preview the proposed comment from the PR branch without posting:

```powershell
$env:GITHUB_REPOSITORY = 'danielsiegl/9crc-monty-sysmlv2-openmbee'
$env:GH_TOKEN = gh auth token
.\.github\scripts\sysml-pr-report.ps1 -Mode Preview -RunId <validation-run-id>
```

The token needs read access to the repository's Actions and pull requests. Run `pwsh -File .github\scripts\sysml-pr-report.Tests.ps1` for the local behavior tests. A full automatic comment test before merging requires a disposable repository with these workflows on its default branch and a PR against that branch; the preview alone does not test GitHub's `workflow_run` trigger or write permissions.

