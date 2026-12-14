use v6;

use IO::String;
use Text::CSV;
use Agrammon::DB::Tag;
use Agrammon::DB::User;
use Agrammon::DB::Variant;

#| Error when a dataset already exists for the user.
class X::Agrammon::DB::Dataset::AlreadyExists is Exception {
    has Str $.dataset-name is required;
    method message {
        "Dataset '$!dataset-name' already exists."
    }
}

#| CSV format error during dataset upload by user.
class X::Agrammon::DB::Dataset::UploadCSVError is Exception {
    has Str $.dataset-name is required;
    has Str $.msg is required;
    method message {
        "CSV format error, dataset '$!dataset-name' couldn't be uploaded: $!msg"
    }
}

#| Database error during dataset upload by user.
class X::Agrammon::DB::Dataset::UploadDatabaseFailure is Exception {
    has Str $.dataset-name is required;
    has Str $.msg is required;
    method message {
        "Database failure, dataset '$!dataset-name' couldn't be uploaded: $!msg"
    }
}

#| Unknown failure during dataset upload by user.
class X::Agrammon::DB::Dataset::UploadUnknowFailure is Exception {
    has Str $.dataset-name is required;
    has Str $.msg is required;
    method message {
        "Unknown failure, dataset '$!dataset-name' couldn't be uploaded: $!msg"
    }
}

#| Error when dataset couldn't be cloned.
class X::Agrammon::DB::Dataset::CloneFailed is Exception {
    has Str $.old-dataset is required;
    has Str $.new-dataset is required;
    has Str $.old-username is required;
    has Str $.new-username is required;
    method message {
        "Dataset '$!old-dataset' of '$!old-username' couldn't be copied to '$!new-dataset' of '$!new-username'."
    }
}

#| Error when dataset couldn't be renamed.
class X::Agrammon::DB::Dataset::RenameFailed is Exception {
    has Str $.dataset-name is required;
    has Str $.old-name is required;
    has Str $.new-name is required;
    method message {
        "Dataset '$!dataset-name' couldn't be renamed from '$!old-name' to '$!new-name'."
    }
}

#| Error when dataset couldn't be reordered.
class X::Agrammon::DB::Dataset::InstanceReorderFailed is Exception {
    has Str $.dataset-name is required;
    method message {
        "Dataset 'Instances of $!dataset-name' couldn't be reordered'."
    }
}

#| Error when an instance already exists for the user.
class X::Agrammon::DB::Dataset::InstanceAlreadyExists is Exception {
    has Str $.name is required;
    method message {
        "Instance '$!name' already exists."
    }
}

#| Error when instance couldn't be deleted.
class X::Agrammon::DB::Dataset::InstanceDeleteFailed is Exception {
    has Str $.instance is required;
    method message {
        "Instance '$!instance' couldn't be deleted."
    }
}

#| Error when instance couldn't be renamed.
class X::Agrammon::DB::Dataset::InstanceRenameFailed is Exception {
    has Str $.old-name is required;
    has Str $.new-name is required;
    method message {
        "Dataset '$!old-name' couldn't be renamed to '$!new-name'."
    }
}

#| Error when input comment couldn't be stored.
class X::Agrammon::DB::Dataset::StoreInputCommentFailed is Exception {
    has Str $.comment is required;
    has Str $.variable is required;
    method message {
        "Couldn't store comment '$!comment' for variable '$!variable'."
    }
}

#| Error when dataset comment couldn't be stored.
class X::Agrammon::DB::Dataset::StoreDatasetCommentFailed is Exception {
    has Str $.comment is required;
    has Str $.dataset is required;
    method message {
        "Couldn't stored comment '$!comment' for dataset '$!dataset'."
    }
}

#| Error when data couldn't be saved.
class X::Agrammon::DB::Dataset::StoreDataFailed is Exception {
    has Str $.variable is required;
    method message {
        "Data for variable '$!variable' couldn't be saved."
    }
}

#| Error when branching data was passed when storing a none-instance variable.
class X::Agrammon::DB::Dataset::InvalidBranchData is Exception {
    has Str $.variable is required;
    method message {
        "Unexpected branching data for none-instance variable '$!variable'."
    }
}

#| Error when branching data couldn't be saved.
class X::Agrammon::DB::Dataset::StoreBranchDataFailed is Exception {
    has Str $.variable is required;
    method message {
        "Branching data for variable '$!variable' couldn't be saved."
    }
}

#| Error when flattened data couldn't be saved.
class X::Agrammon::DB::Dataset::StoreFlattenedDataFailed is Exception {
    has Str $.variable is required;
    method message {
        "Flattened data for variable '$!variable' couldn't be saved."
    }
}

#| Error when tag couldn't be set.
class X::Agrammon::DB::Dataset::SetTagFailed is Exception {
    has Str $.tag-name is required;
    has Str $.dataset-name is required;
    method message {
        "Tag '$!tag-name' couldn't be set on dataset '$!dataset-name'."
    }
}

#| Error when tag couldn't be removed.
class X::Agrammon::DB::Dataset::RemoveTagFailed is Exception {
    has Str $.tag-name is required;
    method message {
        "Tag '$!tag-name' couldn't be removed."
    }
}

class Agrammon::DB::Dataset does Agrammon::DB::Variant {
    has Int  $.id;
    has Str  $.name;
    has Bool $.read-only;
    has Bool $.is-demo;
    has Str  $.model;
    has Str  $.comment;
    has Int  $.records; # this is set in Agrammon::DB::Datasets.load
    has DateTime $.mod-date;
    has DateTime $.created;
    has $.data;
    has Agrammon::DB::Tag  @.tags;
    has Agrammon::DB::User $.user;

    method !create-dataset( $dataset-name, $username, $comment? ) {
        my @ret;
        self.with-db: -> $db {
            @ret = $db.query(q:to/SQL/, $username, $dataset-name, |self!variant, $comment).array;
                INSERT INTO dataset (dataset_name, dataset_pers,
                                     dataset_version, dataset_guivariant, dataset_modelvariant,
                                     dataset_comment)
                  SELECT $2, pers_id,
                         $3, $4, $5,
                         $6
                    FROM pers
                   WHERE pers_email = $1
                RETURNING dataset_id, dataset_name, dataset_mod_date, dataset_created
            SQL
            CATCH {
                .note;
                # new dataset name already exists
                when /unique/ {
                    die X::Agrammon::DB::Dataset::AlreadyExists.new(:$dataset-name);
                }
            }
        }
        return { :id(@ret[0]), :name(@ret[1]), :mod-date(@ret[2]), :created(@ret[3]) };
    }

    method create {
        my $ds = self!create-dataset( $!name, $!user.username, $!comment );
        $!id = $ds<id>;
        $!mod-date = $ds<mod-date>;
        $!created = $ds<created>;
        return self;
    }

    method clone(:$current-username, :$new-username, :$old-dataset, :$new-dataset) {
        my $old-username = $current-username // $!user.username;

        # old and new dataset are identical
        die X::Agrammon::DB::Dataset::AlreadyExists.new(:dataset-name($new-dataset))
            if $old-dataset eq $new-dataset and $old-username eq $new-username;

        my $ds = self!create-dataset( $new-dataset, $new-username);
        my (Str $version, Str $gui, Str $model) = self!variant;
        # Accept source datasets at the active version or any compatible
        # version (e.g. copying a 6.0/6.5.2 dataset on a 6.5.2/7.0.0
        # deployment). The destination row is always at the active version
        # via !create-dataset above; here we just relax the SOURCE lookup
        # so the data + branches actually get copied. Without this, the
        # destination row is created but no data rows are inserted.
        my @versions = ($version, |self!compatible-versions);
        self.with-db: -> $db {
            # clone the source dataset's instances into the new dataset
            $db.query(q:to/SQL/, $ds<id>, $old-username, $old-dataset, $gui, $model, @versions);
                INSERT INTO data_instance (data_instance_dataset, data_instance_name, data_instance_order)
                     SELECT $1, data_instance_name, data_instance_order
                       FROM data_instance
                      WHERE data_instance_dataset = (
                          SELECT dataset_id FROM dataset
                           WHERE dataset_pers         = pers_email2id($2)
                             AND dataset_name         = $3
                             AND dataset_guivariant   = $4
                             AND dataset_modelvariant = $5
                             AND dataset_version      = ANY($6)
                           LIMIT 1
                      )
            SQL

            # clone inputs, remapping each row's instance id to the new dataset's
            # instance of the same name (non-instance rows keep a NULL id)
            $db.query(q:to/SQL/, $ds<id>, $old-username, $old-dataset, $gui, $model, @versions);
                INSERT INTO data (data_dataset, data_var, data_val, data_instance_id, data_comment)
                     SELECT $1, d.data_var, d.data_val, ni.data_instance_id, d.data_comment
                       FROM data d
                       LEFT JOIN data_instance oi ON (d.data_instance_id = oi.data_instance_id)
                       LEFT JOIN data_instance ni ON (ni.data_instance_dataset = $1
                                                  AND ni.data_instance_name = oi.data_instance_name)
                      WHERE d.data_dataset = (
                          SELECT dataset_id FROM dataset
                           WHERE dataset_pers         = pers_email2id($2)
                             AND dataset_name         = $3
                             AND dataset_guivariant   = $4
                             AND dataset_modelvariant = $5
                             AND dataset_version      = ANY($6)
                           LIMIT 1
                      )
            SQL

            # clone branches: one self-describing row each, remapping the row/col
            # vars to the new dataset's data rows by (instance name, var name).
            # No positional zip, no ordering reliance.
            $db.query(q:to/SQL/, $ds<id>, $old-username, $old-dataset, $gui, $model, @versions);
                INSERT INTO branches (branches_row_var, branches_col_var,
                                      branches_row_options, branches_col_options, branches_matrix)
                SELECT nrv.data_id, ncv.data_id,
                       b.branches_row_options, b.branches_col_options, b.branches_matrix
                  FROM branches b
                  JOIN data orv ON (b.branches_row_var = orv.data_id)
                  JOIN data ocv ON (b.branches_col_var = ocv.data_id)
                  LEFT JOIN data_instance ori ON (orv.data_instance_id = ori.data_instance_id)
                  JOIN data_instance nri ON (nri.data_instance_dataset = $1
                                         AND nri.data_instance_name = ori.data_instance_name)
                  JOIN data nrv ON (nrv.data_dataset = $1 AND nrv.data_var = orv.data_var
                                AND nrv.data_instance_id = nri.data_instance_id)
                  JOIN data ncv ON (ncv.data_dataset = $1 AND ncv.data_var = ocv.data_var
                                AND ncv.data_instance_id = nri.data_instance_id)
                 WHERE orv.data_dataset = (
                       SELECT dataset_id FROM dataset
                        WHERE dataset_pers         = pers_email2id($2)
                          AND dataset_name         = $3
                          AND dataset_guivariant   = $4
                          AND dataset_modelvariant = $5
                          AND dataset_version      = ANY($6)
                        LIMIT 1
                   )
            SQL

            # clone flattened distributions: one self-describing row each,
            # remapping the marker var to the new dataset's data row by
            # (instance name, var name). Mirrors the branches clone above but
            # the flattened table references a single var (#431).
            $db.query(q:to/SQL/, $ds<id>, $old-username, $old-dataset, $gui, $model, @versions);
                INSERT INTO flattened (flattened_var, flattened_options, flattened_fractions,
                                       flattened_comments)
                SELECT nfv.data_id, f.flattened_options, f.flattened_fractions,
                       f.flattened_comments
                  FROM flattened f
                  JOIN data ofv ON (f.flattened_var = ofv.data_id)
                  LEFT JOIN data_instance ofi ON (ofv.data_instance_id = ofi.data_instance_id)
                  JOIN data_instance nfi ON (nfi.data_instance_dataset = $1
                                         AND nfi.data_instance_name = ofi.data_instance_name)
                  JOIN data nfv ON (nfv.data_dataset = $1 AND nfv.data_var = ofv.data_var
                                AND nfv.data_instance_id = nfi.data_instance_id)
                 WHERE ofv.data_dataset = (
                       SELECT dataset_id FROM dataset
                        WHERE dataset_pers         = pers_email2id($2)
                          AND dataset_name         = $3
                          AND dataset_guivariant   = $4
                          AND dataset_modelvariant = $5
                          AND dataset_version      = ANY($6)
                        LIMIT 1
                   )
            SQL

            CATCH {
                .note;
                die X::Agrammon::DB::Dataset::CloneFailed.new(:$old-username, :$new-username, :$old-dataset, :$new-dataset);
            }
        }
        return $ds;
    }

    method rename(Str $new) {
        self.with-db: -> $db {
            # old and new name are identical
            die X::Agrammon::DB::Dataset::RenameFailed.new(:dataset-name($new), :old-name($!name), :new-name($new)) if $new eq $!name;

            my $ret = $db.query(q:to/SQL/, $new, $!name, $!user.id);
                UPDATE dataset SET dataset_name = $1
                 WHERE dataset_name = $2 AND dataset_pers = $3
                RETURNING dataset_name
            SQL
            # new dataset name already exists
            CATCH {
                .note;
                when /unique/ {
                    die X::Agrammon::DB::Dataset::AlreadyExists.new(:dataset-name($new));
                }
            }

            # update failed
            die X::Agrammon::DB::Dataset::RenameFailed.new(:dataset-name($new), :old-name($!name), :new-name($new)) unless $ret.rows;

            # rename succeeded
            $!name = $new;
        }
    }

    method submit($email) {
        my $new-dataset = 'newDataset';

        # TODO: move here from Routes.pm
        warn "Submitting dataset and sending mail for submit($email) not yet implemented";
        return $new-dataset;
    }

    method lookup {
        self.with-db: -> $db {
            my $username = $!user.username;
            my $results = $db.query(q:to/SQL/, $username, $!name, |self!variant);
                SELECT dataset_name2id($1,$2,$3,$4,$5)
            SQL
            $!id = $results.value;
        }
        return self;
    }

    #| Set tag on datasets.
    method set-tag(@datasets, $tag-name --> Nil) {
        self.with-db: -> $db {
            my $tag-id = Agrammon::DB::Tag.new( :name($tag-name), :$!user).lookup.id;
            die X::Agrammon::DB::Tag::UnknownTag($tag-name) unless $tag-id;
            for @datasets -> $dataset-name {
                my $ds-id = Agrammon::DB::Dataset.new(
                    :$!user,
                    :%!agrammon-variant,
                    :name($dataset-name)
                ).lookup.id;
                $db.query(q:to/SQL/, $tag-id, $ds-id);
                    INSERT INTO tagds (tagds_tag, tagds_dataset)
                         VALUES       ($1, $2)
                    ON CONFLICT (tagds_tag, tagds_dataset) DO NOTHING
                SQL
                CATCH {
                    # other DB failure
                    .note;
                    die X::Agrammon::DB::Dataset::SetTagFailed.new(:$dataset-name, :$tag-name);
                }
            }
        }
    }

    #| Remove tag from datasets.
    method remove-tag(@datasets, $tag-name --> Nil) {
        self.with-db: -> $db {
            my $tag-id = Agrammon::DB::Tag.new( :name($tag-name), :$!user).lookup.id;
            die X::Agrammon::DB::Tag::UnknownTag($tag-name) unless $tag-id;
            my $username = $!user.username;
            for @datasets -> $dataset-name {
                $db.query(q:to/SQL/, $tag-id, $username, $dataset-name, |self!variant);
                    DELETE FROM tagds
                     WHERE tagds_tag     = $1
                       AND tagds_dataset = dataset_name2id($2,$3,$4,$5,$6)
                SQL
                CATCH {
                    # other DB failure
                    .note;
                    die X::Agrammon::DB::Dataset::RemoveTagFailed.new(:$tag-name);
                }
            }
        }
    }

    # Promote a `(user, name, guivariant, modelvariant)` row whose
    # dataset_version is in compatibleVersions (but not the current
    # Model.version) to the current Model.version. After this UPDATE,
    # the existing strict-version queries find the row normally.
    # No-op if no row matches, or if compatibleVersions is empty.
    method !ensure-version-match {
        my @compat = self!compatible-versions;
        return unless @compat;
        my (Str $version, Str $gui, Str $model) = self!variant;
        self.with-db: -> $db {
            $db.query(q:to/SQL/, $version, $!user.username, $!name, $gui, $model, @compat);
                UPDATE dataset
                   SET dataset_version = $1
                 WHERE dataset_pers         = pers_email2id($2)
                   AND dataset_name         = $3
                   AND dataset_guivariant   = $4
                   AND dataset_modelvariant = $5
                   AND dataset_version      = ANY($6)
                   AND dataset_version     != $1
            SQL
        }
    }

    method load {
        self!ensure-version-match;
        self.with-db: -> $db {
            my $username = $!user.username;
            # A branched variable's data row carries the (flattened, row-major)
            # branch matrix in column 4, for both the row and the col variable —
            # preserving the historical shape the frontend consumes.
            my $results = $db.query(q:to/DATASET/, $username, $!name,  |self!variant);
            SELECT dv.data_var, dv.data_val, dv.data_instance_order,
                   (SELECT array_agg(x ORDER BY ord)
                      FROM unnest(b.branches_matrix) WITH ORDINALITY AS t(x, ord)) AS branches_data,
                   dv.data_comment,
                   (SELECT jsonb_build_object('options',   f.flattened_options,
                                              'fractions', f.flattened_fractions,
                                              'comments',  f.flattened_comments)
                      FROM flattened f WHERE f.flattened_var = dv.data_id) AS flattened_data
              FROM data_view dv
              LEFT JOIN branches b ON (b.branches_row_var = dv.data_id OR b.branches_col_var = dv.data_id)
             WHERE dv.data_dataset=dataset_name2id($1,$2,$3,$4,$5)
               AND dv.data_var not like '%::ignore'
               AND dv.data_var not like '%#flat#%'
             ORDER BY dv.data_instance_order ASC, dv.data_var
            DATASET
            $!data = $results.arrays;
        }
        return self;
    }

    method upload-data($content) {
        my $fh = IO::String.new($content);
        my $csv = Text::CSV.new;
        my $i = 0;
        # Accumulate legacy `_flattenedNN_<key>` rows per (instance, marker var)
        # and fold them into one store-flattened-data call (issue #431 boundary
        # translation). Run-input CSV/JSON cannot carry flattening; only dataset
        # imports can, so this is the sole compat surface.
        my %flat;   # "$instance\0$base" => { var => …, instance => …, options => […], fractions => […] }
        sub flush-flat() {
            for %flat.values -> %g {
                self.store-flattened-data(%g<var>, %g<instance>, %g<options>, %g<fractions>);
                $i++;
            }
            %flat = ();
        }
        while (my @row = $csv.getline($fh)) {
            my ($var-name, $value) = @row;
            next unless $var-name;
            # skip comments
            next if $var-name ~~ /^\#/;
            # #431: GUI-only flattened option rows carry no data of their own
            next if $var-name.contains('#flat#');

            if $var-name ~~ /^ (.+?) '[' (.+?) ']' (.*?) '_flattened' \d ** 1..2 '_' (.+) $/ {
                my $base     = "$0\[]$2";            # marker var, instance-free
                my $instance = ~$1;
                my $key      = (~$3).subst(' ', '_', :g);
                my $slot     = %flat{"$instance\0$base"} //= {
                    :var($base), :$instance, :options([]), :fractions([])
                };
                $slot<options>.push: $key;
                $slot<fractions>.push: $value;
                next;
            }
            # A `=flattened` marker line for a var we're folding: skip it (the
            # flattened row creation sets the marker itself).
            if $value && $value eq 'flattened' {
                next;
            }

            self.store-input($var-name, $value);
            $i++;
        }
        flush-flat();
        CATCH {
            .note;
            when CSV::Diag {
                die X::Agrammon::DB::Dataset::UploadCSVError.new(:dataset-name($!name), :msg(.message));
            }
            when X::Agrammon::DB::Dataset::StoreDataFailed {
                die X::Agrammon::DB::Dataset::UploadDatabaseFailure.new(:dataset-name($!name), :msg(.message));
            }
            default {
                die X::Agrammon::DB::Dataset::UploadUnknowFailure.new(:dataset-name($!name), :msg(.message));
            }
        }
        return $i;
    }

    method store-comment($comment) {

        my $username = $!user.username;

        self.with-db: -> $db {
            my $ret = $db.query(q:to/SQL/, $comment, $username, $!name, |self!variant);
            UPDATE dataset SET dataset_comment = $1, dataset_mod_date = CURRENT_TIMESTAMP
             WHERE dataset_id=dataset_name2id($2,$3,$4,$5,$6)
            RETURNING dataset_comment
            SQL
            $!comment = $comment || Nil;

            # couldn't save comment
            die X::Agrammon::DB::Dataset::StoreDatasetCommentFailed.new(:$comment, :dataset($!name)) unless $ret.rows;

            return $ret.rows;
        }
    }

    method !store-variable-comment($variable, $comment) {
        my $username = $!user.username;
        self.with-db: -> $db {
                my $ret = $db.query(q:to/SQL/, $comment, $username, $!name, |self!variant, $variable);
                UPDATE data SET data_comment = $1
                 WHERE data_dataset=dataset_name2id($2,$3,$4,$5,$6) AND data_var = $7
                                                                    AND data_instance_id IS NULL
                RETURNING data_comment
            SQL
            return $ret.rows if $ret.rows;

            $ret = $db.query(q:to/SQL/, $comment, $username, $!name, |self!variant, $variable);
                INSERT INTO data (data_dataset, data_var, data_comment)
                     VALUES          (dataset_name2id($2,$3,$4,$5,$6), $7, $1)
                RETURNING data_comment
                SQL

            # couldn't save comment
            die X::Agrammon::DB::Dataset::StoreInputCommentFailed.new(:$comment, :$variable) unless $ret.rows;

            $db.query(q:to/SQL/, $!user.username, $!name, |self!variant);
                    UPDATE dataset SET dataset_mod_date = CURRENT_TIMESTAMP
                     WHERE dataset_id=dataset_name2id($1,$2,$3,$4,$5)
            SQL
            return $ret.rows;
        }
    }

    # Resolve (this dataset, $instance name) to a data_instance id, creating the
    # instance row if it does not exist yet (instances are implicit: they exist
    # exactly as long as some variable references them).
    method !instance-id($db, $username, $instance) {
        my $ret = $db.query(q:to/SQL/, $username, $!name, |self!variant, $instance);
            INSERT INTO data_instance (data_instance_dataset, data_instance_name)
                 VALUES (dataset_name2id($1,$2,$3,$4,$5), $6)
            ON CONFLICT (data_instance_dataset, data_instance_name) DO
                 UPDATE SET data_instance_name = EXCLUDED.data_instance_name
            RETURNING data_instance_id
        SQL
        return $ret.value;
    }

    method !store-instance-variable-comment($variable, $instance, $comment) {
        my $username = $!user.username;

        self.with-db: -> $db {
            my $instance-id = self!instance-id($db, $username, $instance);

            my $ret = $db.query(q:to/SQL/, $comment, $instance-id, $variable);
                UPDATE data SET data_comment = $1
                 WHERE data_instance_id = $2 AND data_var = $3
                RETURNING data_comment
            SQL
            return $ret.rows if $ret.rows;

            $ret = $db.query(q:to/SQL/, $comment, $instance-id, $variable);
                INSERT INTO data (data_dataset, data_var, data_comment, data_instance_id)
                     VALUES ((SELECT data_instance_dataset FROM data_instance WHERE data_instance_id = $2), $3, $1, $2)
                RETURNING data_comment
            SQL

            # couldn't save comment
            die X::Agrammon::DB::Dataset::StoreInputCommentFailed.new(:$comment, :$variable) unless $ret.rows;

            $db.query(q:to/SQL/, $!user.username, $!name, |self!variant);
                    UPDATE dataset SET dataset_mod_date = CURRENT_TIMESTAMP
                     WHERE dataset_id=dataset_name2id($1,$2,$3,$4,$5)
            SQL
            return $ret.rows;
        }
    }

    method store-input-comment($var-name, $comment) {
        # #431: a flattened option row (`…#flat#<option>`) is GUI-only identity
        # and has no data row of its own. Storing a comment for it created a
        # stray data row that, on reload, blanked the option's percent.
        die "Refusing to store a comment for flattened-option variable '$var-name'"
            if $var-name.contains('#flat#');
        my $instance;
        my $var = $var-name;
        if $var ~~ s/\[(.+)\]/[]/ {
            $instance = $0;
        }

        $instance ?? self!store-instance-variable-comment($var, $instance, $comment)
                  !! self!store-variable-comment($var, $comment);

        self.with-db: -> $db {
            $db.query(q:to/SQL/, $!user.username, $!name, |self!variant);
                    UPDATE dataset SET dataset_mod_date = CURRENT_TIMESTAMP
                     WHERE dataset_id=dataset_name2id($1,$2,$3,$4,$5)
            SQL
        }
    }

    method !store-variable($variable, $value) {
        my $username = $!user.username;

        self.with-db: -> $db {
            my $ret = $db.query(q:to/SQL/, $value, $username, $!name, |self!variant, $variable);
                UPDATE data SET data_val = $1
                 WHERE data_dataset=dataset_name2id($2,$3,$4,$5,$6) AND data_var = $7
                                                                    AND data_instance_id IS NULL
                RETURNING data_val
            SQL
            return $ret.rows if $ret.rows;

            $ret = $db.query(q:to/SQL/, $value, $username, $!name, |self!variant, $variable);
                INSERT INTO data (data_dataset, data_var, data_val)
                     VALUES          (dataset_name2id($2,$3,$4,$5,$6), $7, $1)
                RETURNING data_val
            SQL

            CATCH {
                "Couldn't store variable $variable";
                .note;
            }

            # couldn't store variable
            die X::Agrammon::DB::Dataset::StoreDataFailed.new($variable) unless $ret.rows;

            return $ret.rows;
        }
    }

    method !store-instance-variable($variable, $instance, $value, @branches?, @options?) {
        my $username = $!user.username;

        self.with-db: -> $db {
            my $instance-id = self!instance-id($db, $username, $instance);

            my $ret = $db.query(q:to/SQL/, $value, $instance-id, $variable);
                UPDATE data SET data_val = $1
                 WHERE data_instance_id = $2 AND data_var = $3
                RETURNING data_id
            SQL

            $ret = $db.query(q:to/SQL/, $value, $instance-id, $variable) unless $ret.rows;
                INSERT INTO data (data_dataset, data_var, data_val, data_instance_id)
                     VALUES ((SELECT data_instance_dataset FROM data_instance WHERE data_instance_id = $2), $3, $1, $2)
                RETURNING data_id
            SQL

            # couldn't store variable
            die X::Agrammon::DB::Dataset::StoreDataFailed.new($variable) unless $ret.rows;

            # Branch matrices are persisted pair-aware via store-branch-data
            # (issue #421 task 3); the per-variable @branches path is retired.
            return $ret.rows;
        }
    }

    method store-input($variable, $value, @branches?, @options?) {
        # #431: flattened percents live in the `flattened` table only
        # (store-flattened-data); never as `…#flat#<option>` data rows.
        die "Refusing to store flattened-option variable '$variable' via store-input; use store-flattened-data"
            if $variable.contains('#flat#');
        my $instance;

        my $var = $variable;
        if $var ~~ s/\[(.+)\]/[]/ {
            $instance = $0;
        }

        if $instance {
            self!store-instance-variable($var, $instance, $value, @branches, @options);
        }
        else {
            die X::Agrammon::DB::Dataset::InvalidBranchData.new(:$variable) if @branches or @options;
            self!store-variable($var, $value);
        }

        self.with-db: -> $db {
            $db.query(q:to/SQL/, $!user.username, $!name, |self!variant);
                    UPDATE dataset SET dataset_mod_date = CURRENT_TIMESTAMP
                     WHERE dataset_id=dataset_name2id($1,$2,$3,$4,$5)
            SQL
        }
    }

    method !delete-variable($var) {

        return unless $var;
        my $username = $!user.username;

        self.with-db: -> $db {
            my $ret = $db.query(q:to/SQL/, $username, $!name, |self!variant, $var);
            DELETE FROM data
             WHERE data_dataset=dataset_name2id($1,$2,$3,$4,$5) AND data_var=$6
                                                                AND data_instance_id IS NULL
            RETURNING data_val
            SQL

            return $ret.rows;
        }
    }

    # Delete a list of variables that no longer match the current model.
    # Each entry comes from the frontend in data_view form, i.e. instance
    # variables are spelled like `Module::Sub[instanceName]::variable` and
    # non-instance variables like `Module::variable`. We translate back to
    # the storage form (data_var with `[]`, data_instance separately) and
    # delete by (data_var, data_instance) pair.
    method delete-variables(@variables --> Int) {
        return 0 unless @variables;
        my $username = $!user.username;
        my $deleted  = 0;

        self.with-db: -> $db {
            for @variables -> $variable {
                my $var      = $variable;
                my $instance = Str;
                if $var ~~ s/\[(.+)\]/[]/ {
                    $instance = ~$0;
                }

                my $ret;
                if $instance.defined {
                    $ret = $db.query(q:to/SQL/, $username, $!name, |self!variant, $var, $instance);
                        DELETE FROM data
                         WHERE data_dataset = dataset_name2id($1,$2,$3,$4,$5)
                           AND data_var      = $6
                           AND data_instance_id = (SELECT data_instance_id FROM data_instance
                                                    WHERE data_instance_dataset = dataset_name2id($1,$2,$3,$4,$5)
                                                      AND data_instance_name = $7)
                        RETURNING data_val
                    SQL
                }
                else {
                    $ret = $db.query(q:to/SQL/, $username, $!name, |self!variant, $var);
                        DELETE FROM data
                         WHERE data_dataset = dataset_name2id($1,$2,$3,$4,$5)
                           AND data_var      = $6
                           AND data_instance_id IS NULL
                        RETURNING data_val
                    SQL
                }
                $deleted += $ret.rows;
            }

            # bump mod date if we actually deleted anything
            if $deleted {
                $db.query(q:to/SQL/, $username, $!name, |self!variant);
                        UPDATE dataset SET dataset_mod_date = CURRENT_TIMESTAMP
                         WHERE dataset_id=dataset_name2id($1,$2,$3,$4,$5)
                SQL
            }
        }
        return $deleted;
    }

    method delete-instance($variable-pattern, $instance --> Nil) {
        # $variable-pattern is retained for API compatibility but no longer
        # needed: deleting the instance row cascades to all its data rows.
        my $username = $!user.username;

        self.with-db: -> $db {
            my $ret = $db.query(q:to/SQL/, $username, $!name, |self!variant, $instance);
                DELETE FROM data_instance
                 WHERE data_instance_dataset = dataset_name2id($1,$2,$3,$4,$5)
                   AND data_instance_name = $6
                RETURNING data_instance_id
            SQL

            # delete failed
            die X::Agrammon::DB::Dataset::InstanceDeleteFailed.new(:$instance) unless $ret.rows;
        }
    }

    method rename-instance($old-name, $new-name, $pattern --> Nil) {
        # $pattern is retained for API compatibility; the instance name is
        # unique per dataset, so a single data_instance row is renamed.
        my $username = $!user.username;

        self.with-db: -> $db {
            # old and new name are identical
            die X::Agrammon::DB::Dataset::InstanceRenameFailed.new(:$old-name, :$new-name) if $old-name eq $new-name;

            my $ret = $db.query(q:to/SQL/, $new-name, $username, $!name, |self!variant, $old-name);
                UPDATE data_instance SET data_instance_name = $1
                 WHERE data_instance_dataset = dataset_name2id($2,$3,$4,$5,$6)
                   AND data_instance_name = $7
                RETURNING data_instance_id
            SQL

            # new instance name already exists
            CATCH {
                .note;
                when /unique/ {
                    die X::Agrammon::DB::Dataset::InstanceAlreadyExists.new(:name($new-name));
                }
            }

            # update failed
            die X::Agrammon::DB::Dataset::InstanceRenameFailed.new(:$old-name, :$new-name) unless $ret.rows;
        }
    }

    method order-instances(@instances) {
        my $username = $!user.username;

        self.with-db: -> $db {
            for @instances.kv -> $i, $pattern {
                $pattern     ~~ / (.+) '[' (.+) ']' /;
                my $instance = $1;
                $db.query(q:to/SQL/, $i, $username, $!name, |self!variant, $instance);
                UPDATE data_instance SET data_instance_order = $1
                 WHERE data_instance_dataset = dataset_name2id($2,$3,$4,$5,$6)
                   AND data_instance_name = $7
                RETURNING data_instance_order
                SQL
            }
        }

        # reordering failed
        CATCH {
            .note;
            die X::Agrammon::DB::Dataset::InstanceReorderFailed.new(:$!name);
        }
    }

    # Ensure a branched variable's data row exists for $instance-id with
    # data_val='branched' and return its data_id. Creating the row here makes
    # store-branch-data self-contained: a branch configured on a freshly added
    # instance no longer depends on a prior per-variable store_data having
    # written the row (issue #421 task 3).
    method !branched-var-id($db, $instance-id, $variable) {
        my $ret = $db.query(q:to/SQL/, $instance-id, $variable);
            UPDATE data SET data_val = 'branched'
             WHERE data_instance_id = $1 AND data_var = $2
            RETURNING data_id
        SQL
        return $ret.value if $ret.rows;

        $ret = $db.query(q:to/SQL/, $instance-id, $variable);
            INSERT INTO data (data_dataset, data_var, data_val, data_instance_id)
                 VALUES ((SELECT data_instance_dataset FROM data_instance WHERE data_instance_id = $1),
                         $2, 'branched', $1)
            RETURNING data_id
        SQL
        return $ret.value;
    }

    method store-branch-data(@vars, Str $instance, %options, @fractions) {
        my $dataset-name = $!name;
        my $row-var = @vars[0];   # frontend convention: vars[0] = row axis
        my $col-var = @vars[1];   #                      vars[1] = col axis

        self.with-db: -> $db {
            my $username    = $!user.username;
            my $instance-id = self!instance-id($db, $username, $instance);

            # store-branch-data owns the full persistence of a branch: make sure
            # the two branched variables exist as data rows (data_val='branched')
            # and capture their ids, then write the single self-describing
            # branches row.
            my $row-id = self!branched-var-id($db, $instance-id, $row-var);
            my $col-id = self!branched-var-id($db, $instance-id, $col-var);

            my @row-options = %options{$row-var}.map(*.subst(' ', '_', :g));
            my @col-options = %options{$col-var}.map(*.subst(' ', '_', :g));
            my @matrix      = @fractions.map({ $_.map(+*).Array }).Array;

            my $ret = $db.query(q:to/SQL/, $row-id, $col-id, @row-options, @col-options, @matrix);
                INSERT INTO branches (branches_row_var, branches_col_var,
                                      branches_row_options, branches_col_options, branches_matrix)
                              VALUES ($1, $2, $3, $4, $5)
                ON CONFLICT (branches_row_var)
                DO
                    UPDATE SET branches_col_var     = EXCLUDED.branches_col_var,
                               branches_row_options = EXCLUDED.branches_row_options,
                               branches_col_options = EXCLUDED.branches_col_options,
                               branches_matrix      = EXCLUDED.branches_matrix
                SQL
            die X::Agrammon::DB::Dataset::StoreBranchDataFailed.new(:variable($row-var)) unless $ret;

            $db.query(q:to/SQL/, $username, $dataset-name, |self!variant);
                    UPDATE dataset SET dataset_mod_date = CURRENT_TIMESTAMP
                     WHERE dataset_id=dataset_name2id($1,$2,$3,$4,$5)
                SQL
        }
    }

    # Copy every branch from $source-instance to $target-instance within this
    # dataset, verbatim: the 'branched' marker data rows plus the
    # self-describing branches rows (own option arrays + matrix). Used when an
    # instance is duplicated. Copying server-side keeps the stored matrix and
    # its option arrays unchanged, so a matrix saved against an older model
    # version (e.g. 4x5) survives the copy intact and the read-time re-keying
    # renders it against the current model (e.g. 4x6) exactly as for the source.
    # This replaces the frontend's per-copy reconstruction, which reshaped the
    # matrix to the *current* option counts and silently dropped it whenever the
    # model's options had drifted since the matrix was stored (#421 follow-up).
    method copy-instance-branches(Str $source-instance, Str $target-instance --> Nil) {
        self.with-db: -> $db {
            my $username = $!user.username;
            my $src-id   = self!instance-id($db, $username, $source-instance);
            my $tgt-id   = self!instance-id($db, $username, $target-instance);

            # 1) ensure each branch-axis variable exists as a 'branched' data
            #    row in the target instance (the copy's per-variable stores
            #    never write branch axes) so the branches rows below can
            #    reference them.
            $db.query(q:to/SQL/, $src-id, $tgt-id);
                INSERT INTO data (data_dataset, data_var, data_val, data_instance_id)
                SELECT (SELECT data_instance_dataset FROM data_instance WHERE data_instance_id = $2),
                       sd.data_var, 'branched', $2
                  FROM data sd
                 WHERE sd.data_instance_id = $1 AND sd.data_val = 'branched'
                ON CONFLICT (data_var, data_instance_id, data_dataset)
                DO UPDATE SET data_val = 'branched'
            SQL

            # 2) clear any existing branches for the target instance, then copy
            #    the source instance's branches verbatim, remapping the row/col
            #    vars to the target instance's data rows by variable name.
            $db.query(q:to/SQL/, $tgt-id);
                DELETE FROM branches b
                 USING data d
                 WHERE (b.branches_row_var = d.data_id OR b.branches_col_var = d.data_id)
                   AND d.data_instance_id = $1
            SQL

            $db.query(q:to/SQL/, $src-id, $tgt-id);
                INSERT INTO branches (branches_row_var, branches_col_var,
                                      branches_row_options, branches_col_options, branches_matrix)
                SELECT trv.data_id, tcv.data_id,
                       b.branches_row_options, b.branches_col_options, b.branches_matrix
                  FROM branches b
                  JOIN data orv ON (orv.data_id = b.branches_row_var)
                  JOIN data ocv ON (ocv.data_id = b.branches_col_var)
                  JOIN data trv ON (trv.data_instance_id = $2 AND trv.data_var = orv.data_var)
                  JOIN data tcv ON (tcv.data_instance_id = $2 AND tcv.data_var = ocv.data_var)
                 WHERE orv.data_instance_id = $1
            SQL

            $db.query(q:to/SQL/, $username, $!name, |self!variant);
                UPDATE dataset SET dataset_mod_date = CURRENT_TIMESTAMP
                 WHERE dataset_id=dataset_name2id($1,$2,$3,$4,$5)
            SQL

            CATCH {
                .note;
                die X::Agrammon::DB::Dataset::StoreBranchDataFailed.new(:variable($source-instance));
            }
        }
    }

    # Ensure a flattened variable's marker data row exists for $instance-id with
    # data_val='flattened' and return its data_id (mirrors !branched-var-id).
    method !flattened-var-id($db, $instance-id, $variable) {
        my $ret = $db.query(q:to/SQL/, $instance-id, $variable);
            UPDATE data SET data_val = 'flattened'
             WHERE data_instance_id = $1 AND data_var = $2
            RETURNING data_id
        SQL
        return $ret.value if $ret.rows;

        $ret = $db.query(q:to/SQL/, $instance-id, $variable);
            INSERT INTO data (data_dataset, data_var, data_val, data_instance_id)
                 VALUES ((SELECT data_instance_dataset FROM data_instance WHERE data_instance_id = $1),
                         $2, 'flattened', $1)
            RETURNING data_id
        SQL
        return $ret.value;
    }

    method store-flattened-data(Str $var, Str $instance, @options, @fractions, @comments?) {
        my $dataset-name = $!name;
        self.with-db: -> $db {
            my $username    = $!user.username;
            my $instance-id = self!instance-id($db, $username, $instance);

            my $var-id     = self!flattened-var-id($db, $instance-id, $var);
            my @opt-keys   = @options.map(*.subst(' ', '_', :g));
            # An unset percent arrives as undefined/'' and is stored as a NULL
            # array element ("not yet set"), distinct from an explicit 0.
            my @fracs      = @fractions.map({ $_.defined && $_ ne '' ?? +$_ !! Real }).Array;

            # Per-option comments, aligned with @options. Without @comments
            # (e.g. dataset upload) the stored comments are kept as they are;
            # an empty comment is stored as NULL.
            my $comments = @comments
                ?? @comments.map({ $_.defined && $_ ne '' ?? ~$_ !! Str }).Array
                !! Nil;

            my $ret = $db.query(q:to/SQL/, $var-id, @opt-keys, @fracs, $comments);
                INSERT INTO flattened (flattened_var, flattened_options, flattened_fractions,
                                       flattened_comments)
                              VALUES ($1, $2, $3, $4::text[])
                ON CONFLICT (flattened_var)
                DO
                    UPDATE SET flattened_options   = EXCLUDED.flattened_options,
                               flattened_fractions = EXCLUDED.flattened_fractions,
                               flattened_comments  = COALESCE(EXCLUDED.flattened_comments,
                                                              flattened.flattened_comments)
                SQL
            die X::Agrammon::DB::Dataset::StoreFlattenedDataFailed.new(:variable($var)) unless $ret;

            $db.query(q:to/SQL/, $username, $dataset-name, |self!variant);
                    UPDATE dataset SET dataset_mod_date = CURRENT_TIMESTAMP
                     WHERE dataset_id=dataset_name2id($1,$2,$3,$4,$5)
                SQL
        }
    }

    method load-branch-data(@var-names, Str $instance) {
        my $data;
        self.with-db: -> $db {
            my $username = $!user.username;
            # Match the branch by EITHER axis variable. The single-row schema
            # designates one variable as the row axis and one as the column axis,
            # but which is which is not guaranteed to line up with the caller's
            # @var-names order — branches migrated from the old two-row layout were
            # assigned row/col by storage order, and the model's branch-variable
            # order can change between versions. We therefore find the pair in
            # either orientation and re-orient the stored matrix to the caller's
            # order (@var-names[0] = row, [1] = col), transposing when it was stored
            # the other way round. This keeps branch reads stable regardless of how
            # the row/col axes happen to be stored.
            # Prefer the canonical orientation (row var = @var-names[0]); fall back
            # to the reversed one (row var = @var-names[1]) for branches stored the
            # other way round. ORDER BY ... LIMIT 1 makes the canonical row win if
            # both happen to exist.
            my @b = $db.query(q:to/SQL/, $username, $!name, |self!variant, @var-names[0], @var-names[1], $instance).hashes;
                SELECT b.branches_row_options, b.branches_col_options, b.branches_matrix,
                       rv.data_var AS stored_row_var
                  FROM branches b
                  JOIN data rv ON (b.branches_row_var = rv.data_id)
                  JOIN data cv ON (b.branches_col_var = cv.data_id)
                 WHERE rv.data_dataset = dataset_name2id($1,$2,$3,$4,$5)
                   AND rv.data_instance_id = (SELECT data_instance_id FROM data_instance
                                               WHERE data_instance_dataset = dataset_name2id($1,$2,$3,$4,$5)
                                                 AND data_instance_name = $8)
                   AND ( (rv.data_var = $6 AND cv.data_var = $7)
                      OR (rv.data_var = $7 AND cv.data_var = $6) )
                 ORDER BY (rv.data_var = $6) DESC
                 LIMIT 1
            SQL
            with @b[0] -> %row {
                # Return the stored matrix row-major together with its own option
                # lists. We do NOT re-orient here: the matrix is laid out as
                # [branches_row_options] x [branches_col_options], but which model
                # variable each axis belongs to is decided by matching option keys
                # against the model (Agrammon::Web::Service.load-branch-data), since
                # the stored row/col *variable* assignment can be crossed.
                $data = {
                    fractions => %row<branches_matrix>.map(*.Slip).Array,
                    options   => [ %row<branches_row_options>, %row<branches_col_options> ],
                };
            }
            else {
                $data = { fractions => Nil, options => [] };
            }
        }
        return $data;
    }

}
