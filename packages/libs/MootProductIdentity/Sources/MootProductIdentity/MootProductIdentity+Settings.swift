// MootProductIdentity+Settings.swift — product settings read from and written to config.json.
// Kept whole past 150 lines: its private helpers and private init are shared by load, the seeder and both writers, and a Swift extension in another file cannot reach private members.

import Foundation
import CoreFoundation

extension MootProductIdentity {

    // MARK: Settings

    /// Product settings read from `config.json` at the root of the configuration
    /// directory. `mootx01 install` and `mootx01 upgrade` both seed
    /// `daemon.stats_store` through `seedDefaultsIfAbsent`; a value already set is
    /// never overwritten. All consumers read through this type so a single edit
    /// to `config.json` is reflected by every component. A `config.json` that the
    /// readability rule refuses (`ConfigJSONText`) reads as defaults, and the
    /// writers and the seeder refuse to change it.
    ///
    /// JSON shape (all keys are optional; unknown keys are silently ignored):
    /// ```json
    /// {
    ///   "daemon": { "stats_store": "<absolute-path>" },
    ///   "fact_extraction": {
    ///     "coreai_asset":     "<absolute path to a .aimodel directory>",
    ///     "coreai_tokenizer": "<absolute path to a tokenizer file>",
    ///     "model_version":    "<string>",
    ///     "native_package":   "<string>"
    ///   },
    ///   "context_distill": {
    ///     "reference_expansion_max_bytes": <int>,
    ///     "reference_expansion_max_ratio": <int>
    ///   },
    ///   "duties": {
    ///     "fact_extraction_batch": <int>,
    ///     "subject_backfill_batch": <int>,
    ///     "fact_source_lease_seconds": <int>,
    ///     "fact_extraction_cadence_seconds": <int>,
    ///     "anomaly_sweep_chests": <int>,
    ///     "chest_rebin_batch": <int>
    ///   },
    ///   "mootai": { "idle_seconds": <int>, "maximum_requests": <int>, "load_timeout_seconds": <int> },
    ///   "signal_log": "<path>", "signal_log_run": "<run id>",
    ///   "models": { "release_catalog": "<URL>" }
    /// }
    /// ```
    /// `coreai_asset` and `coreai_tokenizer` point to CoreAI NuExtract model
    /// files on the host. `model_version` is a free-form version string baked
    /// into the extractor's recipe ID so changing the model clears extraction
    /// debt estate-wide. The four `fact_extraction` keys resolve to `nil` when
    /// absent or empty.
    /// `models.release_catalog` names the model release catalog
    /// (`modelsReleaseCatalogURL`).
    public struct Settings: Sendable {

        /// The name of the settings file inside the configuration directory.
        static let fileName = "config.json"

        /// JSON key path for the daemon stats-store setting, as a display string.
        /// The actual parsing reads `json["daemon"]["stats_store"]`.
        static let daemonStatsStoreKeyPath = "daemon.stats_store"

        // MARK: Resolved values

        /// Override path for the daemon stats store (`daemon.stats_store`).
        /// `nil` means the key was absent — the consumer should fall back to
        /// the platform-default path (`<config-dir>/moot-mgr/stats.sqlite`).
        /// An empty string in the file is treated the same as absent.
        public let daemonStatsStore: String?

        // MARK: Fact-extraction resolved values

        /// Absolute path to the CoreAI NuExtract `.aimodel` directory
        /// (`fact_extraction.coreai_asset`). `nil` when the key is absent or empty.
        public let factExtractionCoreAIAsset: String?

        /// Absolute path to the CoreAI NuExtract tokenizer file
        /// (`fact_extraction.coreai_tokenizer`). `nil` when the key is absent or empty.
        public let factExtractionCoreAITokenizer: String?

        /// Model-version string baked into the recipe ID
        /// (`fact_extraction.model_version`). `nil` when the key is absent or empty.
        /// Changing this value clears bit-28 extraction debt estate-wide on the
        /// next activation (a recipe-ID change triggers the LocusKit registry
        /// transaction that resets the debt).
        public let factExtractionModelVersion: String?

        /// Opt-in native qualification/extraction package manifest
        /// (`fact_extraction.native_package`). `nil` when the key is absent or empty.
        public let factExtractionNativePackage: String?

        // MARK: Duty limits (`duties` object; GeniusLocusKit § DUTY_LIFECYCLE)

        /// `duties.fact_extraction_batch`: sources per fact-extraction batch (default 16).
        public let dutyFactExtractionBatch: Int
        /// `duties.subject_backfill_batch`: rows per subject sweep (default 32: one batch of ~10 s Apple calls fits the cadence).
        public let dutySubjectBackfillBatch: Int
        /// `duties.fact_source_lease_seconds`: the per-source in-flight fence while a
        /// model call runs (default 120; it must exceed the extractor's request timeout).
        public let dutyFactSourceLeaseSeconds: Int
        /// `duties.fact_extraction_cadence_seconds`: the resident's Signal 14 period (default 300).
        public let dutyFactExtractionCadenceSeconds: Int
        /// `duties.anomaly_sweep_chests`: containers scored per anomaly-sweep batch (default 8).
        public let dutyAnomalySweepChests: Int
        /// `duties.chest_rebin_batch`: rooms re-binned per chest-rebin batch (default 1).
        public let dutyChestRebinBatch: Int

        // MARK: The mootai child's limits (`mootai` object)
        // MODELRUNTIMEKIT_SPEC § "The model worker program, mootai" describes
        // the child; this library is where these defaults are stated.

        /// `mootai.idle_seconds`: seconds with nothing in flight before the
        /// mootai child exits (default 120).
        public let mootaiIdleSeconds: Int
        /// `mootai.maximum_requests`: answers after which the mootai child is
        /// recycled (default 256).
        public let mootaiMaximumRequests: Int
        /// `mootai.load_timeout_seconds`: the watchdog for a load, and for a
        /// request that has no deadline (default 600).
        public let mootaiLoadTimeoutSeconds: Int

        /// Maximum expanded reference output bytes (`context_distill.reference_expansion_max_bytes`).
        public let contextDistillReferenceExpansionMaxBytes: Int
        /// Maximum output/input UTF-8 expansion ratio (`context_distill.reference_expansion_max_ratio`).
        public let contextDistillReferenceExpansionMaxRatio: Int

        /// Absolute path of the recall signal log (`signal_log` in
        /// config.json): when present, every union-best matrix-aware recall
        /// appends one JSON line per scored candidate (GeniusLocusKit
        /// `recall_signal_log`). Absent or empty → no log.
        public let signalLog: String?

        /// The run id the signal log's query headers carry (`signal_log_run`
        /// in config.json): the harness's join key with its answer file.
        /// Absent or empty → no run id.
        public let signalLogRun: String?

        // MARK: Model releases

        /// The release catalog's URL when `models.release_catalog` is absent or empty: the
        /// product repository, where model assets ship as `models-*` pre-releases.
        public static let defaultModelsReleaseCatalogURL =
            "https://github.com/codedaptive/mootx01-ce/releases/download/models-catalog/catalog.json"

        /// `models.release_catalog`: the URL of the release catalog that lists,
        /// per model, the current weights ID, the file URLs, their sha256
        /// values and the minimum app version. `defaultModelsReleaseCatalogURL`
        /// when absent or empty.
        public let modelsReleaseCatalogURL: String

        // MARK: Loading

        /// Load settings from `config.json` in the given configuration directory.
        ///
        /// A missing file gives the same values as `{}`. So does a file that
        /// `ConfigJSONText.readable` refuses: every setting holds its default and no
        /// value is read from it. That covers an empty or whitespace-only file, a byte
        /// order mark, a repeated key, a trailing comma, an out-of-bound number, UTF-16,
        /// a control byte, nesting past 64 levels and invalid UTF-8. Readable text whose
        /// top level is not a JSON object gives the same values too.
        ///
        /// Absent or empty optional string keys read as `nil`. An integer key keeps
        /// its default unless it holds a positive whole number: an absent key, a
        /// non-positive value, a boolean, a string or a float literal (even
        /// whole-valued) all keep the default. The release catalog URL takes
        /// `defaultModelsReleaseCatalogURL` when absent or empty. Unknown keys are
        /// silently ignored.
        ///
        /// A symbolic `config.json` is read through the link as the kernel does, so a chain
        /// the kernel refuses to read through reads as missing and `load` returns defaults.
        ///
        /// - Parameter configurationDirectory: The directory that contains
        ///   `config.json`. Defaults to `Storage.configurationDirectory`, the
        ///   one shared by all components in this product family.
        /// - Returns: A `Settings` value with whatever keys were found.
        public static func load(
            configurationDirectory: URL = Storage.configurationDirectory
        ) -> Settings {
            readSettings(from: configurationDirectory.appendingPathComponent(fileName))
        }

        /// Read the settings from the file at `url`, as the URL names it. A symbolic link
        /// in `url` is followed by the kernel, which gives up on a chain longer than its
        /// limit, so such a chain reads as missing and the defaults come back. `load`
        /// reads this way; the seeder passes the resolved path instead (see
        /// `resolvedWritePath`), so its check sees the file that the write replaces.
        private static func readSettings(from url: URL) -> Settings {
            // The readability rule runs before any key is read. A file it refuses
            // is read as defaults, so no key in it is trusted, including one that a
            // lenient parse would find.
            guard
                let data = try? Data(contentsOf: url),
                ConfigJSONText.readable(data),
                let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else {
                return Settings(
                    daemonStatsStore: nil,
                    factExtractionCoreAIAsset: nil,
                    factExtractionCoreAITokenizer: nil,
                    factExtractionModelVersion: nil,
                    modelsReleaseCatalogURL: defaultModelsReleaseCatalogURL)
            }
            let daemon = root["daemon"] as? [String: Any]
            let statsStore = daemon?["stats_store"] as? String
            // Treat an empty string the same as absent — a manually-cleared
            // value should not produce an empty path string downstream.
            let storeOrNil = statsStore.flatMap { $0.isEmpty ? nil : $0 }
            // Parse fact_extraction sub-object: the four keys below, read by name;
            // any other key in it is ignored.
            let factExtraction = root["fact_extraction"] as? [String: Any]
            let coreaiAsset = (factExtraction?["coreai_asset"] as? String)
                .flatMap { $0.isEmpty ? nil : $0 }
            let coreaiTokenizer = (factExtraction?["coreai_tokenizer"] as? String)
                .flatMap { $0.isEmpty ? nil : $0 }
            let modelVersion = (factExtraction?["model_version"] as? String)
                .flatMap { $0.isEmpty ? nil : $0 }
            let distill = root["context_distill"] as? [String: Any]
            // `duties` — batch limits and the fact source lease (§ DUTY_LIFECYCLE).
            // A non-positive or malformed value keeps the default.
            let duties = root["duties"] as? [String: Any]
            // `mootai` — the mootai child's limits; a non-positive or malformed value keeps the default.
            let mootai = root["mootai"] as? [String: Any]
            let catalog = ((root["models"] as? [String: Any])?["release_catalog"] as? String)
                .flatMap { $0.isEmpty ? nil : $0 } ?? defaultModelsReleaseCatalogURL
            return Settings(
                daemonStatsStore: storeOrNil,
                factExtractionCoreAIAsset: coreaiAsset,
                factExtractionCoreAITokenizer: coreaiTokenizer,
                factExtractionModelVersion: modelVersion,
                factExtractionNativePackage: (factExtraction?["native_package"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                signalLog: (root["signal_log"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                signalLogRun: (root["signal_log_run"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                modelsReleaseCatalogURL: catalog,
                contextDistillReferenceExpansionMaxBytes: positiveIntegerOrDefault(distill?["reference_expansion_max_bytes"], fallback: 8_388_608),
                contextDistillReferenceExpansionMaxRatio: positiveIntegerOrDefault(distill?["reference_expansion_max_ratio"], fallback: 64),
                dutyFactExtractionBatch: positiveIntegerOrDefault(duties?["fact_extraction_batch"], fallback: 16),
                dutySubjectBackfillBatch: positiveIntegerOrDefault(duties?["subject_backfill_batch"], fallback: 32),
                dutyFactSourceLeaseSeconds: positiveIntegerOrDefault(duties?["fact_source_lease_seconds"], fallback: 120),
                dutyFactExtractionCadenceSeconds: positiveIntegerOrDefault(duties?["fact_extraction_cadence_seconds"], fallback: 300),
                dutyAnomalySweepChests: positiveIntegerOrDefault(duties?["anomaly_sweep_chests"], fallback: 8),
                dutyChestRebinBatch: positiveIntegerOrDefault(duties?["chest_rebin_batch"], fallback: 1),
                mootaiIdleSeconds: positiveIntegerOrDefault(mootai?["idle_seconds"], fallback: 120),
                mootaiMaximumRequests: positiveIntegerOrDefault(mootai?["maximum_requests"], fallback: 256),
                mootaiLoadTimeoutSeconds: positiveIntegerOrDefault(mootai?["load_timeout_seconds"], fallback: 600))
        }

        // MARK: Writing

        /// Write the default `config.json` into the configuration directory,
        /// but only when `daemon.stats_store` is not already set. Idempotent: a
        /// second call with the same or a user-chosen value leaves the file untouched.
        ///
        /// `mootx01 install` calls this to seed the file with the computed default
        /// so operators can discover and edit it. `mootx01 upgrade` calls it too:
        /// upgrade runs the install routine, whose first step seeds settings.
        ///
        /// The link chain of `config.json` is resolved first (see `resolvedWritePath`), and
        /// the file at its end is what every read and the write in this call touch. A chain
        /// that loops, holds more than 40 links, or cannot be examined (an unsearchable
        /// directory, a non-directory path component), returns `false` before anything is
        /// read or written.
        ///
        /// That resolved file is checked before anything else, and the call refuses without
        /// writing when:
        /// - it cannot be read, a directory included, or `ConfigJSONText.readable` refuses
        ///   its text (an empty or whitespace-only file included);
        /// - its top level is not a JSON object (readable text such as an array, a
        ///   string, a number or `null`);
        /// - its `daemon` value is present and is not a JSON object.
        /// A refused file keeps every byte it had. The refusal comes before the
        /// "already set" check, so a refused file that sets `daemon.stats_store` is
        /// refused too: the seeder does not read a value out of a file it refuses.
        ///
        /// The write is atomic and lands on the resolved file: every link in the chain is
        /// kept, and the replacement keeps that file's mode (see `replaceAtomically`). A
        /// dangling link names the file the write creates, but its directory is not created,
        /// so a missing directory fails the write and the call returns `false`. A failed
        /// write leaves the file unchanged and no temporary file behind (SPEC I-8, B-14).
        ///
        /// - Parameters:
        ///   - defaultStatsStorePath: The path to write when the key is absent.
        ///   - configurationDirectory: Target directory (defaults to `Storage.configurationDirectory`).
        /// - Returns: `true` when `daemon.stats_store` was already set, or when the
        ///   file was written (a missing file, an object without `daemon`, or a
        ///   `daemon` object without `stats_store`). `false` when the link chain loops
        ///   or holds more than 40 links, when the path cannot be examined, when the file
        ///   is refused as above, or when the write fails.
        @discardableResult
        public static func seedDefaultsIfAbsent(
            defaultStatsStorePath: String,
            configurationDirectory: URL = Storage.configurationDirectory
        ) -> Bool {
            // The chain is resolved once, here. Every read below and the write at the end
            // use this path, and the write does not resolve the chain again.
            guard let target = try? resolvedConfigPath(in: configurationDirectory) else {
                return false
            }
            let fm = FileManager.default
            // Checks run before the "already set" short-circuit below, so a file the
            // rule refuses is never reported as set. A missing file starts from an
            // empty object.
            var root: [String: Any] = [:]
            if fm.fileExists(atPath: target) {
                // An I/O error, or text the readability rule refuses, leaves the file
                // as it is. The seeder cannot see the operator's content in that
                // file, so writing over it would destroy that content.
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: target)), ConfigJSONText.readable(data) else {
                    return false
                }
                // Readable text whose top level is not a JSON object is refused and
                // kept as it is (B-14), so text the operator wrote is never overwritten.
                guard let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    return false
                }
                // A `daemon` value that is not an object is refused and kept as it is.
                // A missing `daemon` key is fine: this call adds the object.
                if let daemon = parsed["daemon"], !(daemon is [String: Any]) {
                    return false
                }
                root = parsed
            }
            // Only now is the value read, from the same resolved file. A non-empty
            // `daemon.stats_store` already in it makes this call a no-op.
            if readSettings(from: URL(fileURLWithPath: target)).daemonStatsStore != nil {
                return true
            }
            // Existing keys survive the JSONSerialization round trip. By this point
            // `daemon` is either absent or an object, so this call only adds
            // `stats_store` to it.
            var daemon = root["daemon"] as? [String: Any] ?? [:]
            daemon["stats_store"] = defaultStatsStorePath
            root["daemon"] = daemon
            // The seeder, like the writers, leaves `/` unescaped (SPEC B-20) so a path
            // reads as written in config.json.
            guard
                let written = try? JSONSerialization.data(
                    withJSONObject: root,
                    options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
                )
            else { return false }
            // Ensure the configuration directory exists before writing. The directory of a
            // resolved target is not created, so a dangling link into a missing one fails below.
            try? fm.createDirectory(
                at: configurationDirectory, withIntermediateDirectories: true
            )
            do {
                try replaceAtomically(written, atResolvedPath: target)
                return true
            } catch {
                return false
            }
        }

        /// Replace the file at `target` with `data`, atomically, keeping the file's
        /// permission bits. `target` is a resolved path (see `resolvedWritePath`): it names
        /// the file the write lands on and is not followed as a link. The caller resolves
        /// the chain once, before it reads the file, and passes the result here, so no
        /// second resolution happens.
        ///
        /// Mode: an existing file keeps its permission bits exactly (`st_mode & 0o777`),
        /// whatever the umask. A file that does not exist is created with the default
        /// file mode for the umask.
        ///
        /// Atomicity: the data goes to a temporary sibling in `target`'s directory, so the
        /// rename stays on one filesystem. The sibling is synced, closed, and renamed over
        /// `target`. Any failure after the sibling exists removes it, and `target` keeps
        /// its bytes.
        ///
        /// `Data.write(to:options:.atomic)` is not used: on macOS it replaces a symbolic
        /// link with a regular file, which would sever a chain rather than write into its end.
        ///
        /// - Throws: a POSIX `NSError` whose file path names the step that failed.
        private static func replaceAtomically(_ data: Data, atResolvedPath target: String) throws {
            let keptMode = try existingPermissions(target)
            let directory = (target as NSString).deletingLastPathComponent
            let name = (target as NSString).lastPathComponent
            // The random part keeps the sibling's name clear of existing entries, and
            // O_EXCL makes creation fail rather than overwrite one that exists anyway.
            let temporary = directory + "/." + name + "." + UUID().uuidString + ".tmp"
            // With a kept mode the sibling starts at mode 0 and is given that mode before
            // any byte is written, so it is never wider than the file it replaces. With
            // no file to keep, 0o666 is passed through the umask, the default file mode.
            let createMode: mode_t = keptMode == nil ? 0o666 : 0
            var fd = open(temporary, O_WRONLY | O_CREAT | O_EXCL, createMode)
            guard fd >= 0 else { throw posixError(errno, temporary) }
            // The cleanup below is registered only once the O_EXCL create has succeeded.
            // A failed create throws above and never reaches it, so a same-named entry that
            // some other process made is not removed. `committed` turns true only after the
            // rename; until then the cleanup unlinks the sibling.
            var committed = false
            defer {
                if fd >= 0 { _ = close(fd) }
                if !committed { _ = unlink(temporary) }
            }
            // `fchmod` sets the exact bits, where `open` would have masked them by the umask.
            if let mode = keptMode, fchmod(fd, mode) != 0 { throw posixError(errno, temporary) }
            try writeAll(data, to: fd, path: temporary)
            guard fsync(fd) == 0 else { throw posixError(errno, temporary) }
            let closed = close(fd)
            fd = -1
            guard closed == 0 else { throw posixError(errno, temporary) }
            guard rename(temporary, target) == 0 else { throw posixError(errno, target) }
            committed = true
        }

        /// The path a write to `url` lands on: `url` followed through its symbolic links
        /// one hop at a time, examining each hop with `lstat`. A non-link or `ENOENT`
        /// ends the chain; any other errno throws, including `EACCES` for an unsearchable
        /// directory and `ENOTDIR` for a non-directory component. The end need not exist.
        /// A chain still a link after 40 hops throws `ELOOP`, so a cycle ends here.
        ///
        /// A relative destination is resolved against the directory of the link that
        /// stores it, by joining the two as strings. The kernel then resolves any `..`
        /// against the physical directories, exactly as it would for that link, so the
        /// path is not normalised here.
        ///
        /// The seeder, writer and remover resolve first and then read and write the path
        /// each gets back. The kernel has a read limit on a long link chain, below the 40-hop
        /// cap here, so a read through `url` itself would miss a chain this function follows.
        private static func resolvedWritePath(_ url: URL) throws -> String {
            let maximumLinkHops = 40
            var path = url.path
            var hops = 0
            while try isSymbolicLink(path) {
                guard hops < maximumLinkHops else { throw posixError(ELOOP, url.path) }
                let destination = try FileManager.default.destinationOfSymbolicLink(atPath: path)
                if destination.hasPrefix("/") {
                    path = destination
                } else {
                    path = (path as NSString).deletingLastPathComponent + "/" + destination
                }
                hops += 1
            }
            return path
        }

        /// The path that `config.json` in `configurationDirectory` resolves to. The seeder,
        /// writer and remover use this path, following the chain once per call. An
        /// unexaminable path, a loop, or more than 40 links throws (see `resolvedWritePath`).
        private static func resolvedConfigPath(in configurationDirectory: URL) throws -> String {
            try resolvedWritePath(configurationDirectory.appendingPathComponent(fileName))
        }

        /// True when `lstat` identifies `path` itself as a symbolic link, including a
        /// dangling link. `ENOENT` also returns false; any other examination failure throws.
        private static func isSymbolicLink(_ path: String) throws -> Bool {
            var info = stat()
            guard lstat(path, &info) == 0 else {
                if errno == ENOENT { return false }
                throw posixError(errno, path)
            }
            return info.st_mode & mode_t(S_IFMT) == mode_t(S_IFLNK)
        }

        /// The permission bits (`st_mode & 0o777`) of the file at `path`, or nil when no
        /// file exists there. `path` is a resolved path, never a link, so `stat` reads the
        /// file itself. Any other failure to stat is thrown, since the write could not
        /// succeed either.
        private static func existingPermissions(_ path: String) throws -> mode_t? {
            var info = stat()
            guard stat(path, &info) == 0 else {
                if errno == ENOENT { return nil }
                throw posixError(errno, path)
            }
            return info.st_mode & 0o777
        }

        /// Write every byte of `data` to `fd`, retrying partial writes and interrupted
        /// calls. A zero-byte write of a non-empty buffer is treated as an I/O error so
        /// the loop cannot spin.
        private static func writeAll(_ data: Data, to fd: Int32, path: String) throws {
            try data.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) throws in
                guard let base = buffer.baseAddress else { return }
                var offset = 0
                while offset < buffer.count {
                    let written = write(fd, base + offset, buffer.count - offset)
                    if written > 0 {
                        offset += written
                        continue
                    }
                    if written < 0 && errno == EINTR { continue }
                    throw posixError(written < 0 ? errno : EIO, path)
                }
            }
        }

        /// A POSIX failure as an `NSError` in the POSIX domain, carrying the path it
        /// failed on, so its description reads as the system's message for `code`.
        private static func posixError(_ code: Int32, _ path: String) -> NSError {
            NSError(domain: NSPOSIXErrorDomain, code: Int(code), userInfo: [NSFilePathErrorKey: path])
        }

        /// Merge every `<section>.<key> = value` of `values` into `config.json`
        /// in one write, preserving every other key, and write the file
        /// atomically through any symbolic link (a temporary sibling, then a
        /// rename over the file the link chain names; see `replaceAtomically`),
        /// so either every value is written or the file is unchanged. A missing
        /// file is created as `{}` first. A dangling link creates the file it names; that
        /// file's directory is not created, so a missing directory fails the write.
        ///
        /// The link chain is resolved before anything is read, and the reads and the write
        /// use the resolved path (see `resolvedWritePath`). A file that
        /// `ConfigJSONText.readable` refuses is refused, and so is a file
        /// whose root, or whose `section`, is not a JSON object. Each is refused and
        /// kept as it is, so a write never discards what the operator wrote. `load`
        /// reads a non-object root as `{}` and a non-object section as absent.
        /// `mootx01 models install` writes the `fact_extraction.*` package keys
        /// through it.
        ///
        /// - Throws: `WriteError` naming why the file was left unchanged:
        ///   - `config.json is unreadable`: text the readability rule refuses, or a
        ///     resolved path that is a directory;
        ///   - `config.json is not a JSON object`: a root that is not an object;
        ///   - `config.json <section> is not a JSON object`: a section that is not one;
        ///   - `config.json could not be written: <reason>`: the link chain loops or holds
        ///     more than 40 links, the path cannot be examined (an unsearchable directory
        ///     or a non-directory component), or the write failed; the file and every link
        ///     in its chain are unchanged, and no temporary file is left behind.
        public static func writeValues(
            _ values: [String: String],
            inSection section: String,
            configurationDirectory: URL = Storage.configurationDirectory
        ) throws {
            // The chain is resolved once, here. The reads below and the write use this path.
            let target: String
            do {
                target = try resolvedConfigPath(in: configurationDirectory)
            } catch {
                throw WriteError("config.json could not be written: \(error.localizedDescription)")
            }
            var root: [String: Any] = [:]
            if FileManager.default.fileExists(atPath: target) {
                // The readability rule runs first, so text it refuses is unreadable whatever
                // its shape. A lenient parse would read a repeated key or a trailing comma,
                // so the shape check cannot stand in for the rule.
                guard let data = try? Data(contentsOf: URL(fileURLWithPath: target)), ConfigJSONText.readable(data) else {
                    throw WriteError("config.json is unreadable")
                }
                // Readable text whose top level is not an object is refused and kept as it is.
                guard let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    throw WriteError("config.json is not a JSON object")
                }
                root = parsed
            }
            var object: [String: Any] = [:]
            if let existing = root[section] {
                guard let parsed = existing as? [String: Any] else { throw WriteError("config.json \(section) is not a JSON object") }
                object = parsed
            }
            object.merge(values) { _, new in new }
            root[section] = object
            // `.withoutEscapingSlashes` leaves `/` unescaped so paths read as written,
            // as the Rust port does. The JSON value, not the bytes, is the cross-port
            // contract (SPEC B-20, I-10).
            guard let written = try? JSONSerialization.data(withJSONObject: root,
                                                            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) else {
                throw WriteError("config.json could not be encoded")
            }
            do {
                try FileManager.default.createDirectory(at: configurationDirectory, withIntermediateDirectories: true)
                try replaceAtomically(written, atResolvedPath: target)
            } catch {
                throw WriteError("config.json could not be written: \(error.localizedDescription)")
            }
        }

        /// Remove every key of `keys` from `section` of `config.json` in one
        /// atomic write through any symbolic link (a temporary sibling, then a
        /// rename over the file the link chain names; see `replaceAtomically`),
        /// preserving every other key; a section left empty is removed. A missing
        /// file, a dangling link, a missing section or key is a no-op that writes
        /// nothing. A path that cannot be examined is a failure, not a missing file.
        /// The link chain is resolved before anything is read, and the reads and
        /// the write use the resolved path (see `resolvedWritePath`). A file that
        /// `ConfigJSONText.readable` refuses, and a file whose root or whose `section`
        /// is not a JSON object, is refused and left unchanged, as `writeValues` refuses
        /// it. The refusal comes before the key lookup, so it holds even when the key is
        /// absent. `mootx01 upgrade` removes the preferences it moved into the estate
        /// preferences table through it.
        ///
        /// - Throws: `WriteError` naming why the file was left unchanged:
        ///   - `config.json is unreadable`: text the readability rule refuses, or a
        ///     resolved path that is a directory;
        ///   - `config.json is not a JSON object`: a root that is not an object;
        ///   - `config.json <section> is not a JSON object`: a section that is not one;
        ///   - `config.json could not be written: <reason>`: the link chain loops or holds
        ///     more than 40 links, the path cannot be examined (an unsearchable directory
        ///     or a non-directory component), or the write failed; the file and every link
        ///     in its chain are unchanged, and no temporary file is left behind.
        public static func removeValues(
            _ keys: [String],
            fromSection section: String,
            configurationDirectory: URL = Storage.configurationDirectory
        ) throws {
            // The chain is resolved once, here. The reads below and the write use this path.
            let target: String
            do {
                target = try resolvedConfigPath(in: configurationDirectory)
            } catch {
                throw WriteError("config.json could not be written: \(error.localizedDescription)")
            }
            guard FileManager.default.fileExists(atPath: target) else { return }
            // The readability rule runs first, then the root shape, as in `writeValues`.
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: target)), ConfigJSONText.readable(data) else {
                throw WriteError("config.json is unreadable")
            }
            guard var root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw WriteError("config.json is not a JSON object")
            }
            guard let existing = root[section] else { return }
            guard var object = existing as? [String: Any] else { throw WriteError("config.json \(section) is not a JSON object") }
            guard keys.contains(where: { object[$0] != nil }) else { return }
            for key in keys { object.removeValue(forKey: key) }
            if object.isEmpty { root.removeValue(forKey: section) } else { root[section] = object }
            guard let written = try? JSONSerialization.data(withJSONObject: root,
                                                            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) else {
                throw WriteError("config.json could not be encoded")
            }
            do {
                try replaceAtomically(written, atResolvedPath: target)
            } catch {
                throw WriteError("config.json could not be written: \(error.localizedDescription)")
            }
        }

        // JSON booleans, float literals (any number written with a fraction or
        // an exponent, including whole-valued ones such as 16.0 or 1e3), and
        // out-of-range integers are rejected. JSONSerialization hands back
        // an NSNumber whose CFNumber type is a float for every such literal,
        // which is what the CFNumberIsFloatType guard keys on; `Int(stringValue)`
        // alone would read 16.0 as 16. A nonpositive integer is rejected too:
        // `positiveIntegerOrDefault` returns the fallback for it.
        private static func positiveIntegerOrDefault(_ value: Any?, fallback: Int) -> Int {
            guard let number = value as? NSNumber,
                  CFGetTypeID(number) != CFBooleanGetTypeID(),
                  !CFNumberIsFloatType(number as CFNumber),
                  let integer = Int(number.stringValue), integer > 0 else { return fallback }
            return integer
        }

        // MARK: Private init

        private init(
            daemonStatsStore: String?,
            factExtractionCoreAIAsset: String?,
            factExtractionCoreAITokenizer: String?,
            factExtractionModelVersion: String?,
            factExtractionNativePackage: String? = nil,
            signalLog: String? = nil,
            signalLogRun: String? = nil,
            modelsReleaseCatalogURL: String,
            contextDistillReferenceExpansionMaxBytes: Int = 8_388_608,
            contextDistillReferenceExpansionMaxRatio: Int = 64,
            dutyFactExtractionBatch: Int = 16,
            dutySubjectBackfillBatch: Int = 32,
            dutyFactSourceLeaseSeconds: Int = 120,
            dutyFactExtractionCadenceSeconds: Int = 300,
            dutyAnomalySweepChests: Int = 8,
            dutyChestRebinBatch: Int = 1,
            mootaiIdleSeconds: Int = 120,
            mootaiMaximumRequests: Int = 256,
            mootaiLoadTimeoutSeconds: Int = 600
        ) {
            self.daemonStatsStore = daemonStatsStore
            self.factExtractionCoreAIAsset = factExtractionCoreAIAsset
            self.factExtractionCoreAITokenizer = factExtractionCoreAITokenizer
            self.factExtractionModelVersion = factExtractionModelVersion
            self.factExtractionNativePackage = factExtractionNativePackage
            self.signalLog = signalLog
            self.signalLogRun = signalLogRun
            self.modelsReleaseCatalogURL = modelsReleaseCatalogURL
            self.contextDistillReferenceExpansionMaxBytes = contextDistillReferenceExpansionMaxBytes
            self.contextDistillReferenceExpansionMaxRatio = contextDistillReferenceExpansionMaxRatio
            self.dutyFactExtractionBatch = dutyFactExtractionBatch
            self.dutySubjectBackfillBatch = dutySubjectBackfillBatch
            self.dutyFactSourceLeaseSeconds = dutyFactSourceLeaseSeconds
            self.dutyFactExtractionCadenceSeconds = dutyFactExtractionCadenceSeconds
            self.dutyAnomalySweepChests = dutyAnomalySweepChests
            self.dutyChestRebinBatch = dutyChestRebinBatch
            self.mootaiIdleSeconds = mootaiIdleSeconds
            self.mootaiMaximumRequests = mootaiMaximumRequests
            self.mootaiLoadTimeoutSeconds = mootaiLoadTimeoutSeconds
        }
    }
}
