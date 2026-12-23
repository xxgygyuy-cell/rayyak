begin;

-- Helpful review votes cannot be cast on one's own review.
create or replace function private.prevent_self_review_vote()
returns trigger language plpgsql security definer set search_path = '' as $$
declare review_owner uuid;
begin
  select user_id into review_owner from public.reviews where id = new.review_id;
  if review_owner is null then raise exception 'review not found'; end if;
  if review_owner = new.user_id then raise exception 'cannot vote on your own review' using errcode='23514'; end if;
  if new.user_id is distinct from auth.uid() and not public.is_admin() then
    raise exception 'cannot vote for another user' using errcode='42501';
  end if;
  return new;
end;
$$;
create trigger review_votes_prevent_self before insert or update on public.review_votes
for each row execute function private.prevent_self_review_vote();

-- Keep user-editable review fields separate from moderation/verification fields.
create or replace function private.protect_review_system_fields()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then
    if new.user_id is distinct from old.user_id
      or (new.verification_status is distinct from old.verification_status
          and not (old.verification_status='unverified' and new.verification_status='pending'
            and exists(select 1 from public.verification_requests vr
              where vr.review_id=new.id and vr.user_id=new.user_id and vr.status='pending')))
      or new.moderation_status is distinct from old.moderation_status
      or new.helpful_count is distinct from old.helpful_count then
      raise exception 'protected review fields cannot be changed' using errcode='42501';
    end if;
  end if;
  return new;
end;
$$;
create trigger reviews_protect_system_fields before update on public.reviews
for each row execute function private.protect_review_system_fields();


create or replace function private.mark_review_verification_pending()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  update public.reviews set verification_status='pending'
  where id=new.review_id and user_id=new.user_id and verification_status='unverified';
  return new;
end;
$$;
create trigger verification_request_marks_pending
after insert on public.verification_requests
for each row execute function private.mark_review_verification_pending();

-- Users can only update their own price alerts; price notifications are generated
-- by a trusted scheduled Edge Function after approved price submissions.
create or replace view public.product_rating_summary
with (security_invoker = true) as
select product_id,
       count(*) filter (where moderation_status='published') as review_count,
       round(avg(product_rating) filter (where moderation_status='published'),2) as average_rating,
       count(*) filter (where moderation_status='published' and verification_status='verified') as verified_review_count,
       count(*) filter (where moderation_status='published' and product_rating=5) as rating_5,
       count(*) filter (where moderation_status='published' and product_rating=4) as rating_4,
       count(*) filter (where moderation_status='published' and product_rating=3) as rating_3,
       count(*) filter (where moderation_status='published' and product_rating=2) as rating_2,
       count(*) filter (where moderation_status='published' and product_rating=1) as rating_1
from public.reviews
group by product_id;

create or replace view public.store_rating_summary
with (security_invoker = true) as
select store_id,
       count(*) filter (where moderation_status='published' and store_id is not null) as review_count,
       round(avg(store_rating) filter (where moderation_status='published'),2) as average_rating,
       round(avg(delivery_rating) filter (where moderation_status='published'),2) as delivery_rating,
       round(avg(warranty_rating) filter (where moderation_status='published'),2) as warranty_rating,
       round(avg(service_rating) filter (where moderation_status='published'),2) as service_rating
from public.reviews
where store_id is not null
group by store_id;

grant select on public.product_rating_summary, public.store_rating_summary to anon, authenticated;

-- Explicitly constrain review attachment metadata to the owning review.
create policy review_photos_owner_read on public.review_photos
for select to authenticated using (
  exists(select 1 from public.reviews r where r.id=review_id and r.user_id=(select auth.uid()))
);
create policy review_videos_owner_delete on public.review_videos
for delete to authenticated using (
  exists(select 1 from public.reviews r where r.id=review_id and r.user_id=(select auth.uid()))
);

commit;
