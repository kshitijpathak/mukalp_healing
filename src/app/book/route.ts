import { NextResponse } from "next/server";
import { siteConfig } from "@/lib/site";

export function GET() {
  return NextResponse.redirect(siteConfig.bookingUrl, 307);
}
