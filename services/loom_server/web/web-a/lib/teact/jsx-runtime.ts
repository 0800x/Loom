import Teact, { type Props } from './teact';
export const Fragment = Teact.Fragment;

function create(type: any, props: Props = {}, key?: any) {
  if (key !== undefined) props.key = key;
  const children = props.children;
  if (props.children !== undefined) props.children = undefined;
  return Teact.createElement(type, props, children);
}

export function jsx(type: any, props: Props, key?: any) {
  return create(type, props, key);
}

// Not implemented, reusing jsx for now
export const jsxs = jsx;
export const jsxDEV = jsx;

// Teact accepts CSS text and uses undefined for an unmounted element.
import type { JSX as ReactJSX } from 'react';
export namespace JSX {
  export type Element = ReactJSX.Element;
  export type ElementType = ReactJSX.ElementType;
  export type IntrinsicAttributes = ReactJSX.IntrinsicAttributes;
  export type IntrinsicElements = {
    [K in keyof ReactJSX.IntrinsicElements]: Omit<ReactJSX.IntrinsicElements[K], 'style' | 'ref'> & {
      style?: string;
      ref?: {current: Element | HTMLElement | SVGElement | null | undefined};
    }
  };
}
