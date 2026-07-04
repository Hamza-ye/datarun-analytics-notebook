# Surveillance Provenance

This folder keeps dated build notes, review registers, and investigation
artifacts that should not define the durable surveillance contract.

Current standing: the source metric extraction rule is under review and EPI
status is not a decision-facing dashboard input. Older build notes in this
folder that describe BI or EPI next steps are historical context until the
source rule is accepted, rebuilt, and covered by a consumer boundary.

The stable contract is documented at the parent folder root:

- [../README.md](../README.md)
- [../SURFACE_GUIDE.md](../SURFACE_GUIDE.md)
- [../CANONICAL_LAYER_GUIDE.md](../CANONICAL_LAYER_GUIDE.md)

If historical wording in this folder conflicts with the parent guides, use the
parent guides. In particular, the current contract is HF-period cases plus
catchment/PPC-aware denominator allocation, not direct case assignment to
catchments.
