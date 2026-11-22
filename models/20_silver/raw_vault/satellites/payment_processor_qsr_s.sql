{{ config(materialized="view") }}

{%- set meta -%}
sat_v0: payment_processor_qsr_0_s
hashkey: hk_payment_processor_h
hashdiff: hd_payment_processor_qsr_s
add_is_current_flag: true
{%- endset -%}

{{ datavault4dbt.sat_v1(yaml_metadata=meta) }}
