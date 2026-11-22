{{ config(materialized="view") }}

{%- set meta -%}
sat_v0: merchant_qsr_0_s
hashkey: hk_merchant_h
hashdiff: hd_merchant_qsr_s
add_is_current_flag: true
{%- endset -%}

{{ datavault4dbt.sat_v1(yaml_metadata=meta) }}
