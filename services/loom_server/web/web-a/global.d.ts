type AnyLiteral = Record<string, any>;
type AnyFunction = (...args: any[]) => any;
type AnyToVoidFunction = (...args: any[]) => void;
type NoneToVoidFunction = () => void;
type Falsy = false | 0 | '' | null | undefined;
interface Window { readonly documentPictureInPicture?: {window: Window | null}; }
interface ParentNode { moveBefore?(node: Node, child: Node | null): void; }
