pkgname=candy-icons
pkgver=20261026
pkgrel=1
_commit=750fe2ca7909a721179ec34336042b15808d8ab9 # upstream has no releases
depends=('gtk-update-icon-cache')
url="https://github.com/EliverLara/candy-icons"
source=("${pkgname}-${pkgver}.zip::${url}/archive/${_commit}.zip")
sha256sums=('80ef518e98cb07404ff0541f5948450280026c391b0da17975b2f6be30dcf94c')

package() {
  install -d "${pkgdir}/.local/share/icons/candy-icons"
  cp -r "${srcdir}/candy-icons-${_commit}/." "${pkgdir}/.local/share/icons/candy-icons/"
}
