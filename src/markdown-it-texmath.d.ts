// markdown-it-texmath (vite.config.ts) comes without types.
declare module 'markdown-it-texmath' {
  import type { MarkdownItPlugin } from '@clarusjs/content'
  const texmath: MarkdownItPlugin
  export default texmath
}
