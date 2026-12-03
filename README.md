# Idea

This is meant to collaborate on best practices how to build SysML V2 models in a standardizes fashion to enable model interchange going forward.

# 9C RC Monty Sysmlv2 Example Models!

This repository contains SysML v2 example models of selected subsystems of the 9C RC Monty, a 4WS MOA radio-controlled rock crawler, rather than a complete model of the vehicle. So they are from a real development effort on a real product and not just syntetic.

https://9crc.com/


![9C_02](/images/9C_02.png)

## Validating the models

The models are checked with [sysml-toolkit](https://github.com/Open-MBEE/sysml-toolkit) (`sysmlv2`) against the [SysML v2 standard library](https://github.com/Systems-Modeling/SysML-v2-Release) (release `2026-08`).

The CI workflow also checks them with [OpenSysML](https://github.com/Open-MBEE/OpenSysML), using the standard library bundled with the pinned OpenSysML release: it validates the model (`sysml -validate`), evaluates the computed values listed in `OPENSYSML_EXPRESSIONS` (`sysml -e`) and evaluates the requirements listed in `OPENSYSML_REQUIREMENTS` (`sysml -requirement`).


### Locally (Windows / PowerShell)

```powershell
.\validate.ps1                 # validate all .sysml files (sysmlv2 check)
.\validate.ps1 eval --all      # pass any other sysmlv2 command through
.\validate.ps1 -Update         # re-download the latest sysml-toolkit, then validate
```

On the first run the script downloads the latest Windows release of sysml-toolkit (it verifies the SHA256 checksum) and the SysML v2 standard library into `.bin\`. Later runs reuse them. `.bin\` is git-ignored. Downloading the library requires `git`.

If you change the standard library version, update it in both `validate.ps1` (`$SysmlReleaseVersion`) and the workflow (`SYSML_RELEASE_VERSION`).


