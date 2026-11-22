{%- set meta -%}
parent_hashkey: hk_payment_processor_h
src_hashdiff: hd_payment_processor_qsr_s
src_payload:
  - PAYMENT_NAME
source_model: stg__qsr_transactions
{%- endset -%}

{{ datavault4dbt.sat_v0(yaml_metadata=meta) }}
