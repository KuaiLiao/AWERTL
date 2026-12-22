import AWERTL
import SnapKit
import XCTest

@MainActor
final class LayoutTests: XCTestCase {
    private let bounds = CGRect(x: 0, y: 0, width: 200, height: 80)

    private func withWindow(_ test: (UIWindow, AWERTLManager) -> Void) {
        let manager = AWERTLManager.sharedInstance()
        let previous = manager.enableRTL
        defer { manager.enableRTL = previous }
        manager.enableRTL = false
        let window = UIWindow(frame: bounds)
        test(window, manager)
    }

    func testLeadingInsideMirroredContainerUnderRTLParent() {
        withWindow { window, manager in
            let parent = UIView(frame: bounds)
            parent.awertl_viewType = AWERTLViewTypeNormal
            parent.semanticContentAttribute = .forceRightToLeft
            window.addSubview(parent)
            let container = UIView(frame: bounds)
            container.awertl_viewType = AWERTLViewTypeFlip
            parent.addSubview(container)
            let item = UIView()
            container.addSubview(item)
            item.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                item.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
                item.topAnchor.constraint(equalTo: container.topAnchor),
                item.widthAnchor.constraint(equalToConstant: 40),
                item.heightAnchor.constraint(equalToConstant: 20)
            ])

            window.layoutIfNeeded()
            let original = item.frame
            manager.enableRTL = true
            window.layoutIfNeeded()
            XCTAssertEqual(parent.semanticContentAttribute, .forceRightToLeft)
            XCTAssertEqual(container.effectiveUserInterfaceLayoutDirection, .leftToRight)
            XCTAssertEqual(item.frame.minX, 16, accuracy: 0.01)
            XCTAssertEqual(item.convert(item.bounds, to: parent).minX, 144, accuracy: 0.01)

            manager.enableRTL = false
            window.layoutIfNeeded()
            XCTAssertEqual(container.semanticContentAttribute, .unspecified)
            XCTAssertEqual(item.frame, original)
        }
    }

    func testSnapKitDirectionalEdgesFollowNativeSubtreeAndReturnToMirror() {
        withWindow { window, manager in
            let root = UIView(frame: bounds)
            let container = UIView(frame: bounds)
            let item = UIView()
            window.addSubview(root)
            root.addSubview(container)
            container.addSubview(item)
            item.snp.makeConstraints { make in
                make.directionalEdges.equalToSuperview().inset(
                    NSDirectionalEdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 32))
            }
            manager.enableRTL = true
            window.layoutIfNeeded()
            XCTAssertEqual(item.frame.minX, 16, accuracy: 0.01)
            XCTAssertEqual(item.frame.maxX, 168, accuracy: 0.01)

            root.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants
            window.layoutIfNeeded()
            XCTAssertEqual(container.effectiveUserInterfaceLayoutDirection, .rightToLeft)
            XCTAssertEqual(item.frame.minX, 32, accuracy: 0.01)
            XCTAssertEqual(item.frame.maxX, 184, accuracy: 0.01)

            root.awertl_viewType = AWERTLViewTypeAuto
            window.layoutIfNeeded()
            XCTAssertEqual(item.frame.minX, 16, accuracy: 0.01)
            XCTAssertEqual(item.frame.maxX, 168, accuracy: 0.01)
        }
    }

    func testNativeAnchorsKeepLabelAndPhysicalEdgesAligned() {
        withWindow { window, manager in
            manager.enableRTL = true
            let container = UIView(frame: bounds)
            window.addSubview(container)
            let label = UILabel()
            let reference = UIView()
            for view in [label, reference] {
                container.addSubview(view)
                view.translatesAutoresizingMaskIntoConstraints = false
                view.topAnchor.constraint(equalTo: container.topAnchor).isActive = true
                view.heightAnchor.constraint(equalToConstant: 20).isActive = true
            }
            NSLayoutConstraint.activate([
                label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
                label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -24),
                reference.leftAnchor.constraint(equalTo: container.leftAnchor, constant: 12),
                reference.rightAnchor.constraint(equalTo: container.rightAnchor, constant: -24)
            ])
            window.layoutIfNeeded()
            XCTAssertEqual(label.effectiveUserInterfaceLayoutDirection, .rightToLeft)
            XCTAssertEqual(reference.frame, CGRect(x: 12, y: 0, width: 164, height: 20))
            XCTAssertEqual(label.frame, reference.frame)
        }
    }

    func testSnapKitUpdateAndRemakeWhileMirrored() {
        withWindow { window, manager in
            manager.enableRTL = true
            let container = UIView(frame: bounds)
            let item = UIView()
            window.addSubview(container)
            container.addSubview(item)
            item.snp.makeConstraints { make in
                make.leading.equalToSuperview().offset(16)
                make.top.equalToSuperview()
                make.size.equalTo(40)
            }
            window.layoutIfNeeded()
            XCTAssertEqual(item.frame.minX, 16, accuracy: 0.01)
            item.snp.updateConstraints { make in
                make.leading.equalToSuperview().offset(28)
            }
            window.layoutIfNeeded()
            XCTAssertEqual(item.frame.minX, 28, accuracy: 0.01)
            item.snp.remakeConstraints { make in
                make.edges.equalToSuperview().inset(UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 20))
            }
            for enabled in [true, false, true] {
                manager.enableRTL = enabled
                window.layoutIfNeeded()
                XCTAssertEqual(item.frame, CGRect(x: 8, y: 0, width: 172, height: 80))
            }
        }
    }

    func testMovingBetweenNativeSubtreesRespectsExplicitDirection() {
        withWindow { window, manager in
            manager.enableRTL = true
            let native = UIView(frame: bounds)
            native.awertl_viewType = AWERTLViewTypeNormalWithAllDescendants
            window.addSubview(native)
            let ltr = UIView(frame: bounds)
            ltr.semanticContentAttribute = .forceLeftToRight
            native.addSubview(ltr)
            let branch = UIView(frame: bounds)
            let container = UIView(frame: bounds)
            branch.addSubview(container)
            let item = UIView()
            container.addSubview(item)
            item.snp.makeConstraints { make in
                make.trailing.equalToSuperview().inset(12)
                make.top.equalToSuperview()
                make.size.equalTo(40)
            }
            for (parent, expectedX) in [(native, 12.0), (ltr, 148.0), (native, 12.0)] {
                parent.addSubview(branch)
                window.layoutIfNeeded()
                XCTAssertEqual(item.frame.minX, expectedX, accuracy: 0.01)
            }
            manager.enableRTL = false
            XCTAssertEqual(ltr.semanticContentAttribute, .forceLeftToRight)
            XCTAssertEqual(branch.semanticContentAttribute, .unspecified)
            XCTAssertEqual(container.semanticContentAttribute, .unspecified)
            XCTAssertEqual(item.semanticContentAttribute, .unspecified)
        }
    }

    func testNativeMixedEdgesWithSiblingReferences() {
        checkMixedSiblingReferences(useSnapKit: false)
    }

    func testSnapKitMixedEdgesWithSiblingReferences() {
        checkMixedSiblingReferences(useSnapKit: true)
    }

    private func checkMixedSiblingReferences(useSnapKit: Bool) {
        withWindow { window, manager in
            let screen = UIView(frame: bounds)
            screen.awertl_viewType = AWERTLViewTypeNormal
            window.addSubview(screen)
            let container = UIView(frame: bounds)
            container.awertl_viewType = AWERTLViewTypeFlip
            screen.addSubview(container)
            let icon = UIImageView()
            let label = UILabel()
            let button = UIButton(type: .system)
            let views = [icon, label, button]
            for view in views { container.addSubview(view) }
            if useSnapKit {
                icon.snp.makeConstraints { make in
                    make.left.equalToSuperview().offset(12)
                    make.top.equalToSuperview()
                    make.size.equalTo(24)
                }
                label.snp.makeConstraints { make in
                    make.leading.equalTo(icon.snp.trailing).offset(8)
                    make.top.height.equalTo(icon)
                    make.width.equalTo(60)
                }
                button.snp.makeConstraints { make in
                    make.left.equalTo(label.snp.right).offset(8)
                    make.top.height.equalTo(label)
                    make.width.equalTo(40)
                }
            } else {
                for view in views {
                    view.translatesAutoresizingMaskIntoConstraints = false
                    view.topAnchor.constraint(equalTo: container.topAnchor).isActive = true
                    view.heightAnchor.constraint(equalToConstant: 24).isActive = true
                }
                NSLayoutConstraint.activate([
                    icon.leftAnchor.constraint(equalTo: container.leftAnchor, constant: 12),
                    icon.widthAnchor.constraint(equalToConstant: 24),
                    label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
                    label.widthAnchor.constraint(equalToConstant: 60),
                    button.leftAnchor.constraint(equalTo: label.rightAnchor, constant: 8),
                    button.widthAnchor.constraint(equalToConstant: 40)
                ])
            }
            window.layoutIfNeeded()
            let originals = views.map(\.frame)
            let displayedOriginals = views.map { $0.convert($0.bounds, to: screen) }
            for enabled in [true, false, true] {
                manager.enableRTL = enabled
                window.layoutIfNeeded()
                for (index, view) in views.enumerated() {
                    if enabled {
                        let logicalX: [CGFloat] = [12, 44, 112]
                        let displayedX: [CGFloat] = [164, 96, 48]
                        XCTAssertEqual(view.frame.minX, logicalX[index], accuracy: 0.01)
                        XCTAssertEqual(view.convert(view.bounds, to: screen).minX, displayedX[index], accuracy: 0.01)
                        XCTAssertFalse(view.hasAmbiguousLayout)
                    } else {
                        XCTAssertEqual(view.frame, originals[index])
                        XCTAssertEqual(view.convert(view.bounds, to: screen), displayedOriginals[index])
                        XCTAssertTrue(CATransform3DIsIdentity(view.layer.transform))
                    }
                }
                if !enabled {
                    for view in [container, screen, window] {
                        XCTAssertTrue(CATransform3DIsIdentity(view.layer.transform))
                    }
                }
            }
        }
    }
}
