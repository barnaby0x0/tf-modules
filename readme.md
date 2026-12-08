VERSION="1.0.0"
git tag --delete $VERSION && git push origin --delete $VERSION
git tag -a -m "v$VERSION" $VERSION && git push origin tag $VERSION