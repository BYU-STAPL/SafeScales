-- Storage for quiz question and reading images uploaded from the dashboard.
--
-- The dashboard (src/lib/uploadContentImage.ts) uploads to the public `items`
-- bucket under content/{folder}/{file}. Image URLs are embedded as markdown in
-- question and reading text, which the Flutter app already renders.
--
-- This migration is idempotent: it only creates the bucket if it does not
-- exist and adds policies with unique names, so any policies already created
-- in the Supabase dashboard for `items` keep working.

INSERT INTO storage.buckets (id, name, public)
VALUES ('items', 'items', true)
ON CONFLICT (id) DO NOTHING;

-- Anyone (including the mobile app) can read content images.
DROP POLICY IF EXISTS content_images_select_public ON storage.objects;
CREATE POLICY content_images_select_public
  ON storage.objects FOR SELECT
  TO public
  USING (bucket_id = 'items' AND name LIKE 'content/%');

-- Staff can upload, replace (upsert), and delete content images.
DROP POLICY IF EXISTS content_images_insert_staff ON storage.objects;
CREATE POLICY content_images_insert_staff
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'items'
    AND name LIKE 'content/%'
    AND public.is_staff()
  );

DROP POLICY IF EXISTS content_images_update_staff ON storage.objects;
CREATE POLICY content_images_update_staff
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'items'
    AND name LIKE 'content/%'
    AND public.is_staff()
  )
  WITH CHECK (
    bucket_id = 'items'
    AND name LIKE 'content/%'
    AND public.is_staff()
  );

DROP POLICY IF EXISTS content_images_delete_staff ON storage.objects;
CREATE POLICY content_images_delete_staff
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'items'
    AND name LIKE 'content/%'
    AND public.is_staff()
  );
