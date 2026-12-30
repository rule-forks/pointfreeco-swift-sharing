# pointfreeco-swift-sharing

A fork of [pointfreeco/swift-sharing](https://github.com/pointfreeco/swift-sharing) 2.10.1: its API over rule.codes' packages. Not affiliated with pointfreeco.

The original is the work of pointfreeco, under the MIT licence, and is available at the link above. Its code in this fork keeps that licence and its notice (`LICENSE-MIT`). rule.codes' own code is under the AGPL 3.0 only, so the package as a whole is under the AGPL 3.0 (`LICENSE`), or under the [commercial licence](https://rule.codes/licence), which is not on sale yet.

The API of Point-Free's [swift-sharing](https://github.com/pointfreeco/swift-sharing) 2.10.1, over the forks of the Point-Free packages it takes and rule.codes' [lock](https://github.com/rule-codes/lock) and [file-system](https://github.com/rule-codes/file-system).

Most of the code here is still Point-Free's, unchanged. What rule.codes gives today is the lock, the reading and writing of files behind `fileStorage`, the SwiftUI binding of a `Shared`, and what stands beneath this package: the dependency values, the observation, the schedulers and the issue reporter are the forks in [rule-forks](https://github.com/rule-forks), each over rule.codes' own packages. Use this package when your code, or a library you take, is written against Point-Free's names and the rest of your build takes those forks. New code uses rule.codes' [shared](https://github.com/rule-codes/shared).

Code that is written against Point-Free's library builds against this one when its manifest changes the lines below. The module is still `Sharing`.

```swift
// Point-Free's package
.package(url: "https://github.com/pointfreeco/swift-sharing", from: "2.10.1")
.product(name: "Sharing", package: "swift-sharing")

// This fork
.package(url: "https://github.com/rule-forks/pointfreeco-swift-sharing", branch: "main")
.product(name: "Sharing", package: "pointfreeco-swift-sharing")
```

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

The other packages of Point-Free that a manifest names beside this one change in the same way, since this package takes their forks: `swift-dependencies` becomes `https://github.com/rule-forks/pointfreeco-swift-dependencies`, with `package: "pointfreeco-swift-dependencies"`, and so on.

SwiftPM names a package by the last part of its URL, so the `package:` name changes in every product the manifest takes from it. Where another dependency still takes `https://github.com/pointfreeco/swift-sharing`, the root package also sets a mirror, and SwiftPM fetches this fork in its place. SwiftPM reads the address with `.git` at its end as another one, so write the address as the other dependency writes it: set the line that fits, or both:

```sh
swift package config set-mirror --original https://github.com/pointfreeco/swift-sharing --mirror https://github.com/rule-forks/pointfreeco-swift-sharing
swift package config set-mirror --original https://github.com/pointfreeco/swift-sharing.git --mirror https://github.com/rule-forks/pointfreeco-swift-sharing
```

On Apple platforms a mirror helps only where the package that takes the original declares version 27 too: SwiftPM refuses a package that depends on one with a higher minimum version than its own. Most libraries declare a lower one, and such a library needs a fork of its own before it can stand beside this one there. Linux has no such limit.

The same holds for each other package of Point-Free that a dependency still takes from its own address, such as `https://github.com/pointfreeco/swift-dependencies`: it needs the mirror to its fork too.

Two scratch packages on Linux with Swift 6.4.4 proved the dependency, product and mirror lines on 25 December 2026: one with this fork in the place of the original, and one beside another package that still takes the original's address. Both build and print what the original prints.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It needs Swift 6.4, and Linux or macOS, iOS, tvOS, watchOS or visionOS 27. As in Point-Free's package, `appStorage` and `fileStorage` exist on Apple's platforms only. The traits are Point-Free's: `CustomDump` and `IdentifiedCollections`, on by default, and `CasePaths`, off by default.

The SwiftUI binding is written again because Point-Free's uses `Perception.Bindable`, which the compiler refuses from version 27 on. `Binding($shared)` has the same name and type.

Four of Point-Free's test files do not compile on Linux in Point-Free's package either, because they use Combine, `appStorage` or `fileStorage`. Here those parts stand behind `#if canImport`, so that the rest of three of the files is compiled and tested on Linux; the fourth, `IsLoadingTests.swift`, runs on Apple's platforms only. No expectation is changed.

No rule.codes package depends on this one.

## What differs from Point-Free's package

- test `SharingTests.SharedTests.Persistence.lockingOrderWithDependencies()`: two tasks run in it. One reads a dependency whose default takes half a second to make and then adds one to a shared value; the other reads that shared value meanwhile and expects the addition. Point-Free's dependency library holds one lock while it makes any default, so the second task waits for the first. The fork [pointfreeco-swift-dependencies](https://github.com/rule-forks/pointfreeco-swift-dependencies) holds no lock while it makes a default, so the second task goes on at once and reads the value before the addition. With the lock, a default that waits for a thread that itself reads a dependency waits forever; without it, it does not.

- input `a link in the place of the file` on macOS: a save replaces a symbolic link at the file's path by a plain file, in both packages. Foundation gives that file the mode of the link itself, which its owner may execute; on Linux, where Foundation does the same, everybody may write it. Here it gets the mode of any new file.

- input `a folder in the place of the file` on macOS: a save to a path where a folder stands fails in both packages and leaves the folder. Foundation's error on macOS says that the file does not exist (`ENOENT`). Here the error says that a folder is there (`EISDIR`), as Foundation's does on Linux.

- input `a link to nothing in the place of the folder` on macOS: where the file's folder is a symbolic link that points to nothing, the folder cannot be made in either package. Foundation's error on macOS is an input/output error (`EIO`), though no disk failed. Here the error says that something with that name is there already (`EEXIST`), as Foundation's does on Linux.

`rule codes fork input` gives both packages the same plans of what stands at a path and what a program then does with a shared value kept there, made from a seed by `Tests/Same Input`, and finds the three differences named above as an input and no other. The key's first save writes the bytes to disk before the file takes its name, as Foundation does.

## What is kept from pointfreeco/swift-sharing

Each part goes once a package of rule.codes gives what it gives. Until then it is Point-Free's file, unchanged, but for `FileStorageKey.swift`, whose doc comments are gone and whose layout is rule.codes', and for the references in `Internal`, which stand one type to a file in rule.codes' layout. Two things in them work outside Apple's platforms as they do on them: a change reads the value it is changing, and observers hear of it at once on the main queue. rule.codes' own package for a shared value is [shared](https://github.com/rule-codes/shared).

- `Sources/Sharing/Shared.swift`: the property wrapper `Shared`, whose value need not be `Sendable`, as rule.codes' shared asks.
- `Sources/Sharing/SharedReader.swift`: the property wrapper `SharedReader`, for the same reason.
- `Sources/Sharing/SharedPublisher.swift`: the Combine publisher of a `Shared`, which stands on Point-Free's type.
- `Sources/Sharing/SwiftUIStateSharing.swift`: the SwiftUI state that holds a `Shared`, which stands on Point-Free's type.
- `Sources/Sharing/SharedKey.swift`: the protocol a key that saves conforms to, which users write their own keys against.
- `Sources/Sharing/SharedReaderKey.swift`: the protocol a key that loads conforms to, which users write their own keys against.
- `Sources/Sharing/SharedContinuations.swift`: the continuations and the subscriber that those two protocols hand to a key.
- `Sources/Sharing/SharedKeys/DefaultKey.swift`: a key with a default value, which wraps a key of Point-Free's protocol.
- `Sources/Sharing/SharedKeys/InMemoryKey.swift`: values held in memory by name. The table is a dictionary under rule.codes' lock; what is left of Point-Free's is the shape of a key.
- `Sources/Sharing/SharedKeys/AppStorageKey.swift`: values in the `UserDefaults` instance that the caller hands over, read as `UserDefaults` casts them, with a change read on the next line. rule.codes' [preference](https://github.com/rule-codes/preference) opens a suite by its name, stores each value in a form of its own and tells of a change through an asynchronous stream.
- `Sources/Sharing/SharedKeys/FileStorageKey.swift`: values in a file, saved at once and then at most once a second. Its files are read, written and looked at by rule.codes' file-system, with the errors Foundation gives (`Internal/Files.swift`). The rest stays: the replaceable storage and its dispatch work items show in the interface, and it tells of a write, a move and a delete apart, on the main queue.
- `Sources/Sharing/Internal/Reference.swift`: the two protocols of a reference that holds a value and tells observers, over which the types below stand. Point-Free's one file is split by type, one file each.
- `Sources/Sharing/Internal/_BoxReference.swift`: the reference of a shared value that no key saves. It tells observers on the main queue, holds values that are not `Sendable`, and on Apple's platforms lets a change read the value it is changing. rule.codes' shared tells them on the thread of the change, asks for `Sendable` values, and hangs on such a read.
- `Sources/Sharing/Internal/_PersistentReference.swift`: the reference of a value that a key loads and saves, for the same reasons; it also saves on each change, where rule.codes' shared joins saves.
- `Sources/Sharing/Internal/_AppendKeyPathReference.swift`: the reference to one member of a shared value.
- `Sources/Sharing/Internal/_ReadClosureReference.swift`: the reference that reads through a closure.
- `Sources/Sharing/Internal/_OptionalReference.swift`: the reference that unwraps an optional shared value.
- `Sources/Sharing/Internal/PersistentReferences.swift`: the table of references by key, over Point-Free's references.
- `Sources/Sharing/Internal/PassthroughRelay.swift`: the relay that tells Combine subscribers of a change, used by those references.
- `Sources/Sharing/Internal/SharedChangeTracker.swift`: the tracking of changes for assertions in tests, over those references.
- `Sources/Sharing/Internal/KeyPath+Sendable.swift`: the key paths that may cross threads, as Point-Free's interface names them.
- `Sources/Sharing/Internal/TypeName.swift`: the names of types in Point-Free's messages.
- `Sources/Sharing/Internal/Deprecations.swift`: Point-Free's deprecated names.
- `Sources/Sharing/Traits/CasePaths.swift`: the trait `CasePaths`, which derives a `Shared` case from a `Shared` enum.
- `Sources/Sharing/Traits/CustomDump.swift`: the trait `CustomDump`, which prints a `Shared` as its value.
- `Sources/Sharing/Traits/IdentifiedCollections.swift`: the trait `IdentifiedCollections`, which derives a `Shared` element from a `Shared` collection.
- `Sources/Sharing/Documentation.docc`: Point-Free's documentation of these names.
- `Sources/Sharing/PrivacyInfo.xcprivacy`: the privacy manifest that states the use of `UserDefaults`.
- `Sources/VersionMarkerModules`: two empty modules that mark the versions of the interface.

## Notice

The parts named above as kept, and the tests in `Tests/SharingTests`, are Point-Free's, under the MIT licence in `LICENSE-MIT`. Each file that comes from the upstream keeps its header.

## License

- rule.codes' own code: the AGPL 3.0 only (`LICENSE`), or the [commercial licence](https://rule.codes/licence), which is not on sale yet.
- The original's code: the MIT licence (`LICENSE-MIT`).
