type IconRef = { name: string } | null | undefined;
/** Absolute path of the folder holding every icon file (ends in "/"). */
export declare const iconsDir: string;
/** Absolute path of one icon's file, or null when the client has no texture name. */
export declare function iconPath(icon: IconRef): string | null;
/** Copy every icon into `dest`, e.g. a static site's public folder. */
export declare function copyIcons(dest: string): void;
