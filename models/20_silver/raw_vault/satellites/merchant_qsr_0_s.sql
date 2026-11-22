{%- set meta -%}
parent_hashkey: hk_merchant_h
src_hashdiff: hd_merchant_qsr_s
src_payload:
  - MERCHANT_NAME
source_model: stg__qsr_transactions
{%- endset -%}

{{ datavault4dbt.sat_v0(yaml_metadata=meta) }}
