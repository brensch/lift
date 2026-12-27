/** Joins class names, leaving out what is false. A class doesn't override an
 *  earlier one that sets the same thing (the stylesheet's order decides), so
 *  give one or the other, or a variant (ui/button.tsx). */
export { clsx as cn } from "clsx";
