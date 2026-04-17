# ODRManager (DEV-2)

T-206: ODR Asset Pack Engineering. Tag assignment, prefetch config. Consumes `manifest.json` from SUP (T-402).

## Section 3.1 checklist (WP-I)

- [ ] Asset pack target created in Xcode with tag(s) per manifest
- [ ] ENABLE_ON_DEMAND_RESOURCES=YES in build settings
- [ ] Prefetch order and initial download tags configured
- [ ] .ipa inspection: tokenizer.model absent from main binary
