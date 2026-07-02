-- Create the minimal manual exception layer for the routine MU -> HF authority
-- MVP. This table is intentionally small and should not duplicate generated
-- evidence from ref_core target-list or relationship surfaces.

CREATE SCHEMA IF NOT EXISTS supply_work;

CREATE TABLE IF NOT EXISTS supply_work.supply_routine_authority_exception (
    exception_key text PRIMARY KEY,
    decision_scope text NOT NULL CHECK (
        decision_scope IN (
            'team_mu_context',
            'target_hf_bridge',
            'route_mu_hf',
            'exclude_from_routine'
        )
    ),
    activity_uid text NOT NULL,
    template_uid text,
    source_entity_type text NOT NULL,
    source_entity_key text NOT NULL,
    approved_entity_type text,
    approved_entity_key text,
    decision_status text NOT NULL DEFAULT 'proposed' CHECK (
        decision_status IN ('proposed', 'approved', 'rejected', 'expired')
    ),
    quality_status text NOT NULL DEFAULT 'manual_override' CHECK (
        quality_status IN (
            'valid',
            'valid_with_warning',
            'unresolved',
            'excluded',
            'manual_override'
        )
    ),
    valid_from date,
    valid_to date,
    review_note text NOT NULL,
    reviewed_by text,
    reviewed_at timestamp with time zone,
    created_at timestamp with time zone NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS supply_routine_authority_exception_scope_idx
    ON supply_work.supply_routine_authority_exception (
        decision_scope,
        decision_status
    );

CREATE INDEX IF NOT EXISTS supply_routine_authority_exception_source_idx
    ON supply_work.supply_routine_authority_exception (
        activity_uid,
        template_uid,
        source_entity_type,
        source_entity_key
    );

CREATE OR REPLACE VIEW supply_work.supply_routine_authority_exception_active AS
SELECT
    exception_key,
    decision_scope,
    activity_uid,
    template_uid,
    source_entity_type,
    source_entity_key,
    approved_entity_type,
    approved_entity_key,
    quality_status,
    valid_from,
    valid_to,
    review_note,
    reviewed_by,
    reviewed_at
FROM supply_work.supply_routine_authority_exception
WHERE decision_status = 'approved'
  AND (valid_from IS NULL OR valid_from <= CURRENT_DATE)
  AND (valid_to IS NULL OR valid_to >= CURRENT_DATE);

COMMENT ON TABLE supply_work.supply_routine_authority_exception IS
    'Manual MVP decisions for routine MU -> HF authority. Use only for reviewed exceptions; do not copy generated evidence here.';

COMMENT ON VIEW supply_work.supply_routine_authority_exception_active IS
    'Currently active approved manual decisions for routine MU -> HF authority.';
