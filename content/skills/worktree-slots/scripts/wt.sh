#!/usr/bin/env bash
# Slot-based worktree allocation. See ../SKILL.md.
#
# Linked worktrees live in fixed slots at ../<primary>-wt-<kk> beside the primary checkout, so a
# slot's build output stays warm when a later branch reuses it. A slot is free (detached, unlocked,
# clean), done (on a branch whose PR is merged, unlocked, clean) or busy (anything else). Only prune
# touches other worktrees, and only legacy ones beside the primary checkout.
set -euo pipefail

primary=""
slot_prefix=""
# 1 when the primary is a bare git dir rather than a checkout.
primary_bare=0
# The branch new branches start from and park detaches at; see resolve_base.
base=""
# Total slot disk use, in GiB, above which creating a slot and list print a warning.
warn_gib="${WT_WARN_GIB:-100}"
# Seconds take, park and prune wait for another run's repository lock before giving up.
lock_timeout="${WT_LOCK_TIMEOUT:-1800}"
# The repository lock's path, and 1 while this run holds it; see acquire_lock.
lock_path=""
lock_held=0

usage() {
    echo "usage: $0 take <branch> | take --detach <ref> | park [path] | list | prune [--keep k]" >&2
    exit 2
}

die() {
    echo "worktree: $*" >&2
    exit 1
}

[[ "$warn_gib" =~ ^[0-9]+$ ]] || die "WT_WARN_GIB must be a whole number of GiB"
# Capped at a week, which also keeps it within what flock -w and perl's alarm accept.
if [[ ! "$lock_timeout" =~ ^[0-9]{1,7}$ ]] || [ "$lock_timeout" -gt 604800 ]; then
    die "WT_LOCK_TIMEOUT must be a whole number of seconds, at most 604800 (a week)"
fi

# Keeps the lock's descriptor from every git process: one that git leaves running in the
# background, such as a detached auto gc, would otherwise hold the lock after this run ends. Closed
# in a subshell, not by `command git 9>&-`: bash 3.2 (stock macOS) keeps a builtin's redirected
# descriptor on a saved copy that its children inherit, lock included.
git() { (exec 9>&-; command git "$@"); }

# Takes the repository lock, waiting up to lock_timeout seconds for another run to drop it. take,
# park and prune hold it from their first look at the slots until they are done changing them, so
# concurrent runs never pick, park or remove the same slot. It is a flock(2) lock on
# wt-slots.lock in the git common dir, shared by every worktree and a bare primary, held through
# descriptor 9; the kernel drops it however this process ends. flock(1) takes it, or else (stock
# macOS has no flock) perl does; both lock the same file, so every run excludes every other.
acquire_lock() {
    local common rc=0
    common="$(cd "$primary" && cd "$(git rev-parse --git-common-dir)" && pwd)" ||
        die "cannot find the git dir of $primary"
    lock_path="$common/wt-slots.lock"
    command -v flock >/dev/null || command -v perl >/dev/null ||
        die "locking $lock_path needs flock or perl on PATH"
    trap release_lock EXIT
    trap 'exit 129' HUP
    trap 'exit 130' INT
    trap 'exit 143' TERM
    exec 9>>"$lock_path" || die "cannot open $lock_path"
    lock_fd9 0 || rc=$?
    if [ "$rc" -eq 1 ]; then
        echo "worktree: waiting for $lock_path, held by another wt.sh run" >&2
        rc=0
        lock_fd9 "$lock_timeout" || rc=$?
        [ "$rc" -ne 1 ] || die "gave up after ${lock_timeout}s waiting for $lock_path (WT_LOCK_TIMEOUT)"
    fi
    [ "$rc" -eq 0 ] || die "cannot lock $lock_path (exit $rc)"
    lock_held=1
}

# Locks descriptor 9, waiting up to <seconds> (0: not at all). Exits 1 when another holder kept it
# that long, and otherwise nonzero (saying why on stderr) only on an error. A flock(2) lock belongs
# to the open file description, which perl inherits as descriptor 9 and shares with this shell, so
# the lock stays held by this shell after perl exits.
lock_fd9() {
    if command -v flock >/dev/null; then
        if [ "$1" -eq 0 ]; then flock -n 9; else flock -w "$1" 9; fi
        return
    fi
    perl -MFcntl=:flock -e '
        sub fail { print STDERR "perl: $_[0]: $!\n"; exit 2 }
        open(my $f, ">>&=", 9) or fail "cannot use descriptor 9";
        if ($ARGV[0] == 0) {
            flock($f, LOCK_EX | LOCK_NB) and exit 0;
            exit 1 if $!{EWOULDBLOCK};
        } else {
            $SIG{ALRM} = sub { exit 1 };
            alarm $ARGV[0];
            flock($f, LOCK_EX) and exit 0;
            exit 1 if $!{EINTR};
        }
        fail "cannot lock descriptor 9";
    ' "$1"
}

release_lock() {
    [ "$lock_held" -eq 1 ] || return 0
    lock_held=0
    exec 9>&-
}

# Finds the primary checkout from any worktree of the repository containing <dir>: git's first
# worktree entry. In a bare layout that entry is the bare git dir, which has no work tree, so slots
# beside it are named after the repository instead: <name> for <name>.git, or the parent directory's
# name for a dot-named dir such as .bare.
find_primary() {
    local entry name
    entry="$(git -C "$1" worktree list --porcelain | sed -n '1,2p')"
    primary="$(sed -n '1s/^worktree //p' <<<"$entry")"
    [ -n "$primary" ] || die "$1 is not inside a git repository"
    slot_prefix="$primary-wt-"
    if [ "$(sed -n 2p <<<"$entry")" = bare ]; then
        primary_bare=1
        name="$(basename "$primary" .git)"
        case "$name" in "" | .*) name="$(basename "$(dirname "$primary")")" ;; esac
        slot_prefix="$(dirname "$primary")/$name-wt-"
    fi
}

# Sets base to WT_BASE_BRANCH, or else origin's default branch: origin/HEAD when the clone recorded
# it, otherwise asking origin. Fails when neither knows.
resolve_base() {
    base="${WT_BASE_BRANCH:-}"
    if [ -n "$base" ]; then
        git check-ref-format --branch "$base" >/dev/null 2>&1 || die "WT_BASE_BRANCH '$base' is not a valid branch name"
        return
    fi
    base="$(git -C "$primary" symbolic-ref --quiet refs/remotes/origin/HEAD || true)"
    base="${base#refs/remotes/origin/}"
    if [ -z "$base" ]; then
        base="$(git -C "$primary" ls-remote --symref origin HEAD |
            awk '$1 == "ref:" && $3 == "HEAD" { sub(/^refs\/heads\//, "", $2); print $2 }' || true)"
    fi
    [ -n "$base" ]
}

need_base() {
    resolve_base || die "cannot find origin's default branch; set WT_BASE_BRANCH to the branch to start from"
}

# Fetches origin/<base>. The explicit refspec updates it even under a narrow fetch config.
fetch_base() {
    git -C "$primary" fetch origin "+refs/heads/$base:refs/remotes/origin/$base"
}

slot_path() {
    printf '%s%02d' "$slot_prefix" "$1"
}

# Prints "<k> <path> <branch or empty> <locked: 0/1> <lock reason>" for each linked worktree directly
# beside the primary checkout (a sibling directory), where k is the slot number, or -1 for a legacy
# (non-slot) worktree. Fields are separated by \x1f, which unlike a tab keeps empty fields under read.
linked_worktrees() {
    git -C "$primary" worktree list --porcelain | awk -v primary="$primary" -v parent="$(dirname "$primary")/" -v prefix="$slot_prefix" '
        function flush() {
            rest = substr(path, length(parent) + 1)
            if (path != "" && path != primary && index(path, parent) == 1 && index(rest, "/") == 0) {
                k = substr(path, length(prefix) + 1)
                if (index(path, prefix) != 1 || k !~ /^[0-9][0-9]+$/) k = -1
                printf "%d\037%s\037%s\037%d\037%s\n", k, path, branch, locked, reason
            }
            path = ""; branch = ""; locked = 0; reason = ""
        }
        /^worktree / { flush(); path = substr($0, 10) }
        /^branch /   { branch = substr($0, 19) }
        /^locked/    { locked = 1; reason = substr($0, 8) }
        END          { flush() }
    '
}

# Prints linked_worktrees records for the slots only, sorted by slot number.
slots() {
    linked_worktrees | awk -F'\037' '$1 >= 0' | sort -n
}

# Succeeds when the worktree has uncommitted changes, or cannot be read (e.g. its directory is gone).
is_dirty() {
    local status
    status="$(git -C "$1" status --porcelain --ignore-submodules=none 2>/dev/null)" || return 0
    [ -n "$status" ]
}

# Succeeds when the worktree's only changes are untracked files.
only_untracked() {
    local status
    status="$(git -C "$1" status --porcelain --ignore-submodules=none 2>/dev/null)" || return 1
    [ -n "$status" ] && ! grep -qv '^?? ' <<<"$status"
}

# Succeeds when a git operation (rebase, bisect, merge, cherry-pick, revert) is under way in the
# worktree. These leave HEAD detached, so worktree list shows such a worktree as a detached slot.
operation_in_progress() {
    local gitdir f
    gitdir="$(git -C "$1" rev-parse --absolute-git-dir)" || return 0
    for f in rebase-merge rebase-apply BISECT_LOG MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD; do
        [ ! -e "$gitdir/$f" ] || return 0
    done
    return 1
}

# Tries to make an unlocked detached slot whose only changes are untracked files free by moving it
# to origin/<base>: a slot parked before the base learned to ignore some build or tool output shows
# those files as untracked. Moves only a slot whose HEAD the base already contains and that has no
# operation under way, so no commit or in-progress work is left behind, and moves it back unless the
# move made it clean. Git refuses a checkout that would overwrite an untracked file.
refresh_stale_slot() {
    local path="$1" old
    old="$(git -C "$path" rev-parse HEAD)" || return 0
    git -C "$path" merge-base --is-ancestor "$old" "refs/remotes/origin/$base" || return 0
    [ "$old" != "$(git -C "$primary" rev-parse "refs/remotes/origin/$base")" ] || return 0
    ! operation_in_progress "$path" || return 0
    git -C "$path" checkout --quiet --detach "refs/remotes/origin/$base" 2>/dev/null || return 0
    if update_submodules "$path" --quiet && ! is_dirty "$path"; then
        echo "worktree: moved $path to origin/$base; its untracked files are ignored there"
        return 0
    fi
    git -C "$path" checkout --quiet --detach "$old" &&
        update_submodules "$path" --quiet ||
        echo "worktree: warning: could not return $path to $old after moving it to origin/$base"
}

gh_ok=1
# Records whether gh can answer PR queries, saying so once when it cannot. Runs in the main shell
# because pr_state is called from command substitutions, whose assignments would be lost.
check_gh() {
    if ! command -v gh >/dev/null || ! gh auth status >/dev/null 2>&1; then
        gh_ok=0
        echo "worktree: gh is missing or unauthenticated; slots on a branch count as busy" >&2
    fi
}

# Prints the branch's PR state: MERGED when a PR merged and none is open, OPEN, CLOSED, NONE, or
# UNKNOWN when gh is unavailable.
pr_state() {
    local states
    if [ "$gh_ok" -eq 0 ] ||
        ! states="$(cd "$primary" && gh pr list --state all --head "$1" --json state --jq '.[].state')"; then
        echo UNKNOWN
        return
    fi
    if grep -qx OPEN <<<"$states"; then
        echo OPEN
    elif grep -qx MERGED <<<"$states"; then
        echo MERGED
    elif [ -n "$states" ]; then
        echo CLOSED
    else
        echo NONE
    fi
}

# Succeeds when no PR for <branch> is open and a merged PR from this repository (not a fork) has the
# branch's tip as its head, or a head that contains the tip. A branch that gained commits after its
# PR merged, or that only shares its name with a fork's merged PR, fails.
merged_at_tip() {
    local branch="$1" tip oid oids
    [ "$(pr_state "$branch")" = MERGED ] || return 1
    oids="$(cd "$primary" && gh pr list --state merged --head "$branch" --json headRefOid,isCrossRepository \
        --jq '.[] | select(.isCrossRepository | not) | .headRefOid')" || return 1
    tip="$(git -C "$primary" rev-parse --verify --quiet "refs/heads/$branch")" || return 1
    while IFS= read -r oid; do
        [ -n "$oid" ] || continue
        [ "$oid" != "$tip" ] || return 0
        ! git -C "$primary" merge-base --is-ancestor "$tip" "$oid" 2>/dev/null || return 0
    done <<<"$oids"
    return 1
}

# Prints free, done or busy for one slot. A slot on the base branch is busy, so its branch is never deleted.
slot_state() {
    local path="$1" branch="$2" locked="$3"
    if [ "$locked" -eq 1 ] || is_dirty "$path"; then
        echo busy
    elif [ -z "$branch" ]; then
        echo free
    elif [ "$branch" != "$base" ] && [ "$(pr_state "$branch")" = MERGED ]; then
        echo "done"
    else
        echo busy
    fi
}

warn_disk_use() {
    local kib dirs
    dirs=("$slot_prefix"[0-9][0-9]*)
    [ -e "${dirs[0]}" ] || return 0
    kib="$(du -sk "${dirs[@]}" 2>/dev/null | awk '{ s += $1 } END { print s + 0 }' || true)"
    if [ "$kib" -gt $((warn_gib * 1024 * 1024)) ]; then
        echo "worktree: slots use $((kib / 1024 / 1024)) GiB (over WT_WARN_GIB=$warn_gib); consider '$0 prune'" >&2
    fi
}

# Checks out the submodule commits a worktree's HEAD records, fetching from the primary checkout's
# clones rather than the .gitmodules remote, which may be unreachable (e.g. no SSH key for GitHub).
# A bare primary has no clones, so there the .gitmodules remote is used.
update_submodules() {
    local path="$1" key sub_path name
    shift
    local url_overrides=()
    if [ "$primary_bare" -eq 0 ]; then
        while read -r key sub_path; do
            name="${key#submodule.}"
            name="${name%.path}"
            url_overrides+=(-c "submodule.$name.url=$primary/$sub_path")
        done < <(git config -f "$path/.gitmodules" --get-regexp '^submodule\..*\.path$' || true)
    fi
    # Git refuses a local-path submodule URL over the file transport by default.
    # The +-guard keeps an empty array legal under set -u on bash older than 4.4 (stock macOS).
    git -C "$path" -c protocol.file.allow=always ${url_overrides[@]+"${url_overrides[@]}"} submodule update "$@" --recursive
}

# Sets <branch>'s upstream to origin/<branch>. Written directly because --track refuses a ref that
# the remote's fetch refspec does not map, as in a clone that fetches only main.
track_origin() {
    git -C "$primary" config "branch.$1.remote" origin
    git -C "$primary" config "branch.$1.merge" "refs/heads/$1"
}

# Fast-forwards <branch>, just checked out in slot <path>, to origin/<branch> when strictly behind
# it, and warns when the two have diverged. An equal or ahead branch is left as it is. Moving the
# branch only after git agreed to check it out keeps a branch busy elsewhere (e.g. mid-rebase in
# another worktree, which worktree list shows as detached) from being touched.
follow_origin() {
    local path="$1" branch="$2" remote="refs/remotes/origin/$2"
    if git -C "$path" merge-base --is-ancestor "$remote" HEAD; then
        return
    elif git -C "$path" merge-base --is-ancestor HEAD "$remote"; then
        git -C "$path" merge --ff-only --quiet "$remote"
        echo "worktree: fast-forwarded $branch to origin/$branch"
    else
        echo "worktree: warning: $branch and origin/$branch have diverged; checking out $branch as it is"
    fi
}

# Puts <branch> in a slot, or with --detach <commit> puts that commit there detached, and prints
# the slot path last on stdout.
take() {
    local branch="$1" commit="" existing k path slot_branch locked registered branch_exists=0 remote_exists=0
    local chosen="" chosen_branch="" created=0 rc=0
    if [ "$1" = --detach ]; then
        branch=""
        commit="$2"
    else
        git check-ref-format --branch "$branch" >/dev/null || die "invalid branch name '$branch'"
    fi
    # Held from here, so a concurrent take of the same branch sees this one's slot.
    acquire_lock

    existing=""
    if [ -n "$branch" ]; then
        existing="$(git -C "$primary" worktree list --porcelain |
            awk -v ref="branch refs/heads/$branch" '/^worktree / { w = substr($0, 10) } $0 == ref { print w }')"
    fi
    # A live worktree is left alone, so its branch is not fast-forwarded to origin.
    if [ -n "$existing" ]; then
        echo "worktree: $branch is already checked out" >&2
        echo "$existing"
        return
    fi

    {
        check_gh
        need_base
        fetch_base
        # Asking origin directly ignores a stale origin/<branch> whose remote branch is gone; exit 2
        # means absent, anything else nonzero is a failure, not a reason to fork from the base.
        if [ -n "$branch" ]; then
            git -C "$primary" ls-remote --exit-code origin "refs/heads/$branch" >/dev/null || rc=$?
            case "$rc" in
                0) remote_exists=1 ;;
                2) ;;
                *) die "cannot ask origin about $branch (git ls-remote exit $rc)" ;;
            esac
        fi
        # The explicit refspec updates origin/<branch> even under a narrow fetch config.
        if [ "$remote_exists" -eq 1 ]; then
            git -C "$primary" fetch --quiet origin "+refs/heads/$branch:refs/remotes/origin/$branch" ||
                die "cannot fetch $branch from origin"
        fi
        # Submodules clone from the primary checkout's clones, so refresh those first.
        if [ "$primary_bare" -eq 0 ]; then
            git -C "$primary" submodule foreach --quiet 'git fetch --quiet origin'
        fi
        if [ -n "$branch" ] && git -C "$primary" show-ref --verify --quiet "refs/heads/$branch"; then
            branch_exists=1
        fi

        # Free slots first, so gh is asked about branch slots only when no free slot exists.
        while IFS=$'\x1f' read -r k path slot_branch locked _; do
            [ -z "$slot_branch" ] || continue
            if [ "$locked" -eq 0 ] && only_untracked "$path"; then
                refresh_stale_slot "$path"
            fi
            if [ "$(slot_state "$path" "" "$locked")" = free ]; then
                chosen="$path"
                break
            elif [ "$locked" -eq 1 ]; then
                echo "worktree: skipping detached slot $path: locked"
            elif [ ! -d "$path" ]; then
                echo "worktree: skipping detached slot $path: its directory is missing"
            else
                echo "worktree: skipping detached slot $path: uncommitted changes (see git -C $path status)"
            fi
        done < <(slots)
        if [ -z "$chosen" ]; then
            while IFS=$'\x1f' read -r k path slot_branch locked _; do
                if [ -n "$slot_branch" ] && [ "$(slot_state "$path" "$slot_branch" "$locked")" = "done" ]; then
                    chosen="$path"
                    chosen_branch="$slot_branch"
                    break
                fi
            done < <(slots)
        fi

        if [ -n "$chosen" ]; then
            if [ -n "$commit" ]; then
                git -C "$chosen" checkout --detach "$commit"
            elif [ "$branch_exists" -eq 1 ]; then
                # A failed checkout leaves the slot as it was: unlocked, and still free or done.
                git -C "$chosen" checkout "$branch"
                if [ "$remote_exists" -eq 1 ]; then
                    follow_origin "$chosen" "$branch"
                fi
            elif [ "$remote_exists" -eq 1 ]; then
                git -C "$chosen" checkout --no-track -b "$branch" "refs/remotes/origin/$branch"
                track_origin "$branch"
            else
                git -C "$chosen" checkout -b "$branch" "refs/remotes/origin/$base"
            fi
            update_submodules "$chosen"
            if [ -n "$chosen_branch" ]; then
                git -C "$primary" branch -D "$chosen_branch"
            fi
        else
            registered="$(git -C "$primary" worktree list --porcelain)"
            k=0
            while [ -e "$(slot_path "$k")" ] || grep -qxF "worktree $(slot_path "$k")" <<<"$registered"; do
                k=$((k + 1))
            done
            chosen="$(slot_path "$k")"
            if [ -n "$commit" ]; then
                git -C "$primary" worktree add --detach "$chosen" "$commit"
            elif [ "$branch_exists" -eq 1 ]; then
                # A refused add creates no slot.
                git -C "$primary" worktree add "$chosen" "$branch"
                if [ "$remote_exists" -eq 1 ]; then
                    follow_origin "$chosen" "$branch"
                fi
            elif [ "$remote_exists" -eq 1 ]; then
                git -C "$primary" worktree add --no-track -b "$branch" "$chosen" "refs/remotes/origin/$branch"
                track_origin "$branch"
            else
                git -C "$primary" worktree add -b "$branch" "$chosen" "refs/remotes/origin/$base"
            fi
            update_submodules "$chosen" --init
            warn_disk_use
            created=1
        fi
        # A detached slot is unlocked only when free, so the lock is what keeps it busy until parked.
        git -C "$primary" worktree lock --reason "${branch:-detached at $commit}" "$chosen"
        # The git lock now claims the slot, so a slow hook need not keep other runs waiting.
        release_lock
        # The slot is locked first so a failed hook leaves it held for the branch.
        if [ "$created" -eq 1 ] && [ -x "$chosen/.worktree-setup" ]; then
            (cd "$chosen" && ./.worktree-setup) || die ".worktree-setup failed in $chosen"
        fi
    } >&2
    echo "$chosen"
}

# Prints the top of the worktree containing <dir>, climbing out of any submodule.
worktree_root() {
    local root super
    root="$(git -C "$1" rev-parse --show-toplevel)" || die "$1 is not inside a git repository"
    while super="$(git -C "$root" rev-parse --show-superproject-working-tree)" && [ -n "$super" ]; do
        root="$super"
    done
    echo "$root"
}

# Detaches a slot at origin/<base> and unlocks it, leaving its branch alone.
park() {
    local path="$1" k slot locked found=""
    [ "$path" != "$primary" ] || die "refusing to park the primary checkout"
    acquire_lock
    while IFS=$'\x1f' read -r k slot _ locked _; do
        [ "$slot" = "$path" ] && found="$locked"
    done < <(slots)
    [ -n "$found" ] || die "$path is not a worktree slot"
    ! is_dirty "$path" || die "$path has uncommitted changes"

    need_base
    fetch_base
    git -C "$path" checkout --detach "refs/remotes/origin/$base"
    update_submodules "$path"
    if [ "$found" -eq 1 ]; then
        git -C "$primary" worktree unlock "$path"
    fi
    echo "Parked $path" >&2
}

list() {
    local k path branch locked reason dirty pr
    check_gh
    {
        printf '%s\t%s\t%s\t%s\t%s\t%s\n' SLOT PATH BRANCH LOCKED DIRTY PR
        while IFS=$'\x1f' read -r k path branch locked reason; do
            dirty=no
            is_dirty "$path" && dirty=yes
            pr=-
            [ -n "$branch" ] && pr="$(pr_state "$branch")"
            if [ "$locked" -eq 1 ]; then
                reason="${reason:-yes}"
            else
                reason=-
            fi
            printf '%02d\t%s\t%s\t%s\t%s\t%s\n' "$k" "$path" "${branch:-free}" "$reason" "$dirty" "$pr"
        done < <(slots)
    } | column -t -s $'\t'
    warn_disk_use
}

# Removes free and done slots, highest-numbered first, keeping the lowest <keep> free ones, and legacy
# (non-slot) worktrees that are unlocked, clean and on a merged branch, saying why it keeps the rest.
prune() {
    local keep=0 k path branch locked state kept=0 left i reason
    local paths=() branches=()
    if [ $# -gt 0 ]; then
        if [ "$1" != --keep ] || [ $# -ne 2 ] || [[ ! "$2" =~ ^[0-9]+$ ]]; then usage; fi
        keep="$2"
    fi
    acquire_lock
    check_gh
    # Without a resolvable base, the primary's HEAD branch is the one to protect.
    if ! resolve_base; then
        base="$(git -C "$primary" symbolic-ref --quiet HEAD || true)"
        base="${base#refs/heads/}"
    fi

    while IFS=$'\x1f' read -r k path branch locked _; do
        state="$(slot_state "$path" "$branch" "$locked")"
        if [ "$state" = free ]; then
            if [ "$kept" -lt "$keep" ]; then
                kept=$((kept + 1))
            else
                paths+=("$path")
                branches+=("")
            fi
        elif [ "$state" = "done" ]; then
            paths+=("$path")
            branches+=("$branch")
        fi
    done < <(slots)

    while IFS=$'\x1f' read -r k path branch locked _; do
        if [ "$locked" -eq 1 ]; then
            reason=locked
        elif [ ! -d "$path" ]; then
            reason="directory missing"
        elif is_dirty "$path"; then
            reason="uncommitted changes"
        elif [ -z "$branch" ]; then
            reason=detached
        elif [ "$branch" = "$base" ]; then
            reason="base branch"
        elif state="$(pr_state "$branch")" && [ "$state" != MERGED ]; then
            reason="PR $state"
        else
            paths+=("$path")
            branches+=("$branch")
            continue
        fi
        echo "Kept $path: $reason"
    done < <(linked_worktrees | awk -F'\037' '$1 < 0')

    # In reverse, so slots go highest-numbered first.
    for ((i = ${#paths[@]} - 1; i >= 0; i--)); do
        path="${paths[i]}"
        branch="${branches[i]}"
        # Initialized submodules make git refuse a plain remove; the clean check above makes
        # --force safe.
        git -C "$primary" worktree remove --force "$path"
        echo "Removed $path"
        if [ -n "$branch" ]; then
            git -C "$primary" branch -D "$branch"
        fi
    done

    # A branch no worktree has checked out (e.g. one whose slot was parked) is deleted once a merged
    # PR holds its tip; the rest are listed. Git refuses to delete a branch that a worktree is
    # rebasing or bisecting, which shows as checked out nowhere; that branch is kept with a warning.
    left=""
    while IFS= read -r branch; do
        if merged_at_tip "$branch"; then
            git -C "$primary" branch -D "$branch" ||
                echo "worktree: warning: could not delete merged branch $branch"
        else
            left+="  $branch"$'\n'
        fi
    done < <(git -C "$primary" for-each-ref --format='%(refname:lstrip=2)%09%(worktreepath)' refs/heads |
        awk -F'\t' -v base="$base" '$2 == "" && $1 != base { print $1 }')
    if [ -n "$left" ]; then
        echo "Local branches not checked out in any worktree (left alone):"
        printf '%s' "$left"
    fi
}

[ $# -gt 0 ] || usage
command="$1"
shift
case "$command" in
    take)
        if [ "${1:-}" = --detach ]; then
            [ $# -eq 2 ] || usage
            # Resolved here, in the caller's worktree, so per-worktree refs such as FETCH_HEAD work.
            commit="$(git rev-parse --verify --quiet "$2^{commit}")" || die "cannot resolve '$2' to a commit"
            find_primary .
            take --detach "$commit"
        else
            [ $# -eq 1 ] || usage
            find_primary .
            take "$1"
        fi
        ;;
    park)
        [ $# -le 1 ] || usage
        [ "$(git -C "${1:-.}" rev-parse --is-bare-repository 2>/dev/null)" != true ] ||
            die "refusing to park the bare git dir"
        root="$(worktree_root "${1:-.}")"
        find_primary "$root"
        park "$root"
        ;;
    list) [ $# -eq 0 ] || usage; find_primary .; list ;;
    prune) find_primary .; prune "$@" ;;
    *) usage ;;
esac
