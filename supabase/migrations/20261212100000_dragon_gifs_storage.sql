-- Storage for animated dragon GIFs uploaded from the dashboard.
--
-- Dragons live inside classes.assets (jsonb). Each dragon asset keeps its static
-- stage images in `stages` ({ egg, baby, teen, adult }) and may now also carry
-- optional animated versions in `gifs` with the same keys. No table columns are
-- required; the dashboard writes the public URLs into the asset JSON.
--
-- Objects are stored in the public `dragon-gifs` bucket under
-- {dragon_id}/{stage}-{timestamp}.gif.
--
-- This migration is idempotent and uses its own bucket and policy names so it
-- does not interfere with the `items` bucket policies.

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('dragon-gifs', 'dragon-gifs', true, 10485760, ARRAY['image/gif'])
ON CONFLICT (id) DO UPDATE
  SET public = EXCLUDED.public,
      file_size_limit = EXCLUDED.file_size_limit,
      allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Anyone (including the mobile app) can read dragon GIFs.
DROP POLICY IF EXISTS dragon_gifs_select_public ON storage.objects;
CREATE POLICY dragon_gifs_select_public
  ON storage.objects FOR SELECT
  TO public
  USING (bucket_id = 'dragon-gifs');

-- Staff can upload, replace (upsert), and delete dragon GIFs.
DROP POLICY IF EXISTS dragon_gifs_insert_staff ON storage.objects;
CREATE POLICY dragon_gifs_insert_staff
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'dragon-gifs'
    AND public.is_staff()
  );

DROP POLICY IF EXISTS dragon_gifs_update_staff ON storage.objects;
CREATE POLICY dragon_gifs_update_staff
  ON storage.objects FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'dragon-gifs'
    AND public.is_staff()
  )
  WITH CHECK (
    bucket_id = 'dragon-gifs'
    AND public.is_staff()
  );

DROP POLICY IF EXISTS dragon_gifs_delete_staff ON storage.objects;
CREATE POLICY dragon_gifs_delete_staff
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'dragon-gifs'
    AND public.is_staff()
  );
