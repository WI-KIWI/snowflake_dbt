{{ config(materialized="view") }}

{%- set meta -%}
sat_v0: card_holder_qsr_0_s
hashkey: hk_card_h
hashdiff: hd_card_holder_qsr_s
add_is_current_flag: true
{%- endset -%}

{{ datavault4dbt.sat_v1(yaml_metadata=meta) }}
