# T-206: ODR Asset Pack Engineering (Xcode) – Section 3.1 Checklist

**Owner:** DEV-2 (App and Delivery Lead)  
**Source:** WP-I  
**Depends on:** T-402 (manifest.json and ODR artifacts from SUP)

## Xcode configuration

1. **Asset catalog / On-Demand Resources**
   - Create an Asset Pack (or use Resource Tags) for the tag(s) listed in `manifest.json`.
   - Tag names must match the manifest exactly (e.g. `tokenizer-model` or as supplied by SUP).

2. **Build settings**
   - `ENABLE_ON_DEMAND_RESOURCES = YES`
   - Set prefetch/initial download order per product requirements (e.g. tokenizer tag as high priority).

3. **Tag assignment**
   - Map each ODR asset (e.g. tokenizer.model) to the tag from manifest.
   - Ensure checksums in manifest match built assets (SUP delivers manifest with SHA-256).

4. **Prefetch config**
   - Configure which tags are requested at first launch vs on-demand.
   - Document in RUNBOOK (DEV-3) how to trigger download in simulator/tests.

## Definition of done

- Asset pack builds and is wired to app target.
- Config matches charter and manifest (T-402).
- .ipa inspection confirms tokenizer.model is not in main binary (audit T-503).
