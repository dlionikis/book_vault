import Image, { type ImageProps } from 'next/image';

type CoverImageProps = Omit<ImageProps, 'src' | 'unoptimized'> & { src: string };

export default function CoverImage({ src, alt, ...props }: CoverImageProps) {
  // The local image endpoint authenticates the browser session. Next's image
  // optimizer fetches server-side without that cookie. S3 URLs are presigned.
  const path = new URL(src, 'http://localhost').pathname;
  return <Image {...props} src={src} alt={alt} unoptimized={path.startsWith('/api/images/')} />;
}
