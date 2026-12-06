-- Área Investidor: novo tipo de registo cifrado ("investment").
alter table public.records drop constraint if exists records_kind_check;
alter table public.records add constraint records_kind_check check (kind in (
  'profile', 'account', 'category', 'movement', 'commitment', 'budget',
  'goal', 'goal_contribution', 'kixikila', 'kixikila_record', 'investment'
));
