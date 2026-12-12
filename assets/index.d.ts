type IconRef = { name: string } | null | undefined;
/** This package's version; icons are pinned to it. */
export declare const version: string;
/** jsDelivr base URL for this exact version, for everforge's `iconUrl(icon, { base })`. */
export declare const cdnBase: string;
/** The bundled file for an Everforge icon, or null when the client has no texture name. */
export declare function iconFile(icon: IconRef): URL | null;
