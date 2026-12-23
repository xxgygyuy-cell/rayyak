begin;

-- Public assets. Invoices are deliberately private.
insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types) values
('product-images','product-images',true,10485760,array['image/jpeg','image/png','image/webp']),
('review-media','review-media',true,52428800,array['image/jpeg','image/png','image/webp','video/mp4','video/webm']),
('user-avatars','user-avatars',true,5242880,array['image/jpeg','image/png','image/webp']),
('purchase-invoices','purchase-invoices',false,10485760,array['image/jpeg','image/png','image/webp','application/pdf']),
('post-covers','post-covers',true,10485760,array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

create policy public_asset_read on storage.objects for select to anon, authenticated
using (bucket_id in ('product-images','review-media','user-avatars','post-covers'));

create policy avatar_owner_upload on storage.objects for insert to authenticated
with check (bucket_id='user-avatars' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy avatar_owner_update on storage.objects for update to authenticated
using (bucket_id='user-avatars' and (storage.foldername(name))[1]=(select auth.uid())::text)
with check (bucket_id='user-avatars' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy avatar_owner_delete on storage.objects for delete to authenticated
using (bucket_id='user-avatars' and (storage.foldername(name))[1]=(select auth.uid())::text);

create policy invoice_owner_upload on storage.objects for insert to authenticated
with check (bucket_id='purchase-invoices' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy invoice_owner_read on storage.objects for select to authenticated
using (bucket_id='purchase-invoices' and ((storage.foldername(name))[1]=(select auth.uid())::text or public.is_admin()));
create policy invoice_admin_delete on storage.objects for delete to authenticated
using (bucket_id='purchase-invoices' and public.is_admin());

create policy review_media_authenticated_upload on storage.objects for insert to authenticated
with check (bucket_id='review-media' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy review_media_owner_delete on storage.objects for delete to authenticated
using (bucket_id='review-media' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy product_images_admin_write on storage.objects for all to authenticated
using (bucket_id='product-images' and public.is_admin())
with check (bucket_id='product-images' and public.is_admin());
create policy post_covers_admin_write on storage.objects for all to authenticated
using (bucket_id='post-covers' and public.is_admin())
with check (bucket_id='post-covers' and public.is_admin());

-- Explicitly remove broad default table privileges; grant only what client flows need.
revoke all on all tables in schema public from anon, authenticated;
grant select on public.profiles, public.categories, public.products, public.product_images,
  public.stores, public.store_products, public.product_prices, public.reviews,
  public.review_photos, public.review_videos, public.review_votes, public.questions,
  public.answers, public.store_replies, public.posts, public.homepage_sections,
  public.featured_products, public.legal_pages, public.sponsored_content, public.user_badges
  to anon, authenticated;
grant select on public.profiles to anon, authenticated;
grant update (username, display_name, avatar_path, bio) on public.profiles to authenticated;
grant insert on public.reviews, public.review_votes, public.questions, public.answers,
  public.review_reports, public.store_reports, public.product_requests, public.store_requests,
  public.contact_messages, public.price_alerts, public.product_prices, public.verification_requests,
  public.review_photos, public.review_videos, public.after_six_month_surveys, public.store_replies
  to authenticated;
grant update (product_rating, store_rating, delivery_rating, warranty_rating, service_rating, pros, cons, body, purchase_price, currency, purchase_place, purchase_date) on public.reviews to authenticated;
grant delete on public.reviews to authenticated;
grant update, delete on public.review_votes, public.questions, public.answers,
  public.price_alerts, public.after_six_month_surveys, public.review_photos, public.review_videos
  to authenticated;
grant select, update on public.notifications to authenticated;
grant select on public.price_alerts, public.after_six_month_surveys, public.admin_audit_logs to authenticated;
grant select on public.verification_requests, public.review_reports, public.store_reports,
  public.product_requests, public.store_requests, public.contact_messages, public.points_ledger
  to authenticated;
-- Admin CRUD privileges are safe because every affected table has admin-only RLS write policies.
grant insert, update, delete on public.categories, public.products, public.product_images,
  public.stores, public.store_products, public.product_prices, public.posts,
  public.site_settings, public.homepage_sections, public.featured_products,
  public.legal_pages, public.sponsored_content to authenticated;
grant update on public.review_reports, public.store_reports, public.product_requests,
  public.store_requests, public.contact_messages to authenticated;
grant usage, select on all sequences in schema public to authenticated;

-- These grants do not bypass RLS. Admin access remains governed by public.is_admin().
commit;
