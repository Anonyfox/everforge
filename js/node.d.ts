// everforge/node: the images as files (Node only).

/** The package's assets folder: serve it as is, e.g. `app.use('/everforge', express.static(assetsDir))`. */
export declare const assetsDir: string;
/** An image's or icon's file on disk, or null for an icon without a texture. */
export declare function assetFile(asset: { readonly path: string | null } | null | undefined): string | null;
/** Copies every image (and manifest.json) into `dest`, e.g. a static site's public folder. */
export declare function copyAssets(dest: string): void;
