"""Project the published recording script into a Flutter demo fixture."""

import argparse
import json
from pathlib import Path
from urllib.parse import urljoin, urlsplit


def build_fixture(root, asset_base):
    cast = json.loads((root / "story/cast.json").read_text(encoding="utf-8"))
    manifest = json.loads((root / "out/manifest.json").read_text(encoding="utf-8"))
    with (root / "story/timeline.jsonl").open(encoding="utf-8") as timeline:
        records = (json.loads(line) for line in timeline if line.strip())
        events = [
            event for event in records if event["type"] == "post"
            and event.get("service") == "misskey"
            and event["t"] <= 0
        ]
    users = {user["id"]: user for user in cast["users"]}
    photos = {photo["name"]: photo for photo in manifest["photos"]}
    recent = sorted(
        (event for event in events if event["user"] in users and event.get("text") and not event.get("replyTo")),
        key=lambda event: event["t"],
        reverse=True,
    )
    photo_post = next((event for event in recent if any(name in photos for name in event.get("media") or [])), None)
    poll_post = next((event for event in recent if event.get("poll")), None)
    selected = {event["id"]: event for event in [photo_post, poll_post, *recent] if event is not None}

    def image(path):
        return urljoin(asset_base, path) if asset_base and path else None

    posts = []
    for event in list(selected.values())[:8]:
        user = users[event["user"]]
        media = [photos[name] for name in event.get("media") or [] if name in photos]
        posts.append({
            "text": event["text"],
            "cw": event.get("cw"),
            "author": {
                "id": user["id"],
                "name": user["displayName"],
                "handle": user["handle"],
                "avatar": image(user.get("avatar")),
            },
            "poll": event.get("poll"),
            "media": [{
                "id": photo["name"],
                "url": image(photo["file"]),
                "thumbnail": image(photo.get("thumbnail")),
                "width": photo["width"],
                "height": photo["height"],
                "alt": photo.get("caption"),
            } for photo in media] if asset_base else [],
        })
    if not posts:
        raise ValueError("No Misskey backlog posts found in story/timeline.jsonl")
    return posts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--asset-base")
    args = parser.parse_args()
    if args.asset_base:
        base = urlsplit(args.asset_base)
        if base.scheme not in ("http", "https") or not base.netloc or base.query or base.fragment:
            parser.error("--asset-base must be an HTTP(S) media directory URL")
    fixture = build_fixture(args.root, args.asset_base.rstrip("/") + "/" if args.asset_base else None)
    args.output.write_text(
        json.dumps({"RASQ_DEMO_STORY": json.dumps(fixture, ensure_ascii=False)}, ensure_ascii=False),
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
